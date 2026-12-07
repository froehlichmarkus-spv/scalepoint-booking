defmodule TymeslotWeb.Dashboard.PlanLiveTest do
  use TymeslotWeb.ConnCase, async: false

  @moduletag :live
  @moduletag :payments

  import Phoenix.LiveViewTest
  import Tymeslot.AuthTestHelpers
  import Tymeslot.ConfigTestHelpers
  import Tymeslot.Factory
  import Tymeslot.Test.ClockHelpers

  alias Tymeslot.Plans
  alias TymeslotWeb.Dashboard.PlanNoticeComponent
  alias TymeslotWeb.Helpers.LocaleFormat

  setup %{conn: conn} do
    user = insert(:user, onboarding_completed_at: DateTime.utc_now(:second))
    insert(:profile, user: user)
    %{conn: log_in_user(conn, user), user: user}
  end

  test "a free account says so, and the price is marked net", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert state(view) == "free"
    assert html =~ "You are on Free."
    refute html =~ "You are on Pro."
    refute html =~ "Pro features are paused."
    assert html =~ "5 €"
    assert html =~ "50 €"
    assert length(Floki.find(Floki.parse_document!(html), "[data-testid=price-tax]")) == 2
    assert html =~ "net, plus VAT"
  end

  test "german copy says the price is net of VAT", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/dashboard/plan?locale=de")

    assert html =~ "netto zzgl. MwSt."
    assert html =~ "Du nutzt Free."
    refute html =~ "net, plus VAT"
  end

  test "german past-due and paused copy follows the plan", %{conn: conn, user: user} do
    until = DateTime.add(DateTime.utc_now(:second), 3, :day)

    put_plan(user, %{
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(until)
    })

    {:ok, _view, html} = live(conn, ~p"/dashboard/plan?locale=de")

    assert html =~ "Die Zahlung ist fehlgeschlagen. Aktualisiere deine Zahlungsmethode."
    assert html =~ "Pro bleibt verfügbar bis #{day(until)}"
    assert html =~ "Abrechnung verwalten"
    refute html =~ "Manage billing"
    refute html =~ "You are on Pro."
    assert hd(action_ids(html)) == "plan-portal"

    put_plan(user, %{
      "plan" => "free",
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(DateTime.add(DateTime.utc_now(:second), -1, :day))
    })

    {:ok, _view, paused} = live(conn, ~p"/dashboard/plan?locale=de")

    assert paused =~ "Pro-Funktionen sind pausiert."
    assert paused =~ "Pro reaktivieren"
  end

  test "a trial shows the day it ends", %{conn: conn, user: user} do
    ends = DateTime.add(DateTime.utc_now(:second), 10, :day)
    put_plan(user, %{"status" => "trialing", "trial_ends_at" => DateTime.to_iso8601(ends)})

    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert state(view) == "trialing"
    assert html =~ "Pro trial until #{day(ends)}"
    refute html =~ "You are on Pro."
    refute has_element?(view, "[data-testid=payment-failed]")
  end

  test "a subscription set to end keeps Pro until that day and can be resumed", %{
    conn: conn,
    user: user
  } do
    ends = DateTime.add(DateTime.utc_now(:second), 12, :day)

    put_plan(user, %{
      "status" => "active",
      "cancel_at_period_end" => true,
      "current_period_end" => DateTime.to_iso8601(ends)
    })

    {:ok, view, html} = live(conn, ~p"/dashboard/plan")
    date = LocaleFormat.format_date(DateTime.to_date(ends), "en")

    assert state(view) == "canceling"
    assert html =~ "Pro ends on #{date}. You keep all Pro features until then."
    refute html =~ "You are on Pro."
    refute html =~ "Pro features are paused."
    assert has_element?(view, "#plan-resume-subscription[data-testid=resume-subscription]")

    assert has_element?(
             view,
             "#plan-manage-billing[data-testid=manage-billing]",
             "Manage billing"
           )

    assert Floki.attribute(Floki.parse_document!(html), "#plan-portal", "action") == [
             "/dashboard/plan/portal"
           ]

    assert Floki.attribute(Floki.parse_document!(html), "#plan-resume-subscription", "type") == [
             "submit"
           ]
  end

  test "the same ending is said in German, with a German date", %{conn: conn, user: user} do
    ends = DateTime.add(DateTime.utc_now(:second), 12, :day)

    put_plan(user, %{
      "status" => "active",
      "cancel_at_period_end" => true,
      "current_period_end" => DateTime.to_iso8601(ends)
    })

    {:ok, view, html} = live(conn, ~p"/dashboard/plan?locale=de")
    date = LocaleFormat.format_date(DateTime.to_date(ends), "de")

    assert state(view) == "canceling"
    assert html =~ "Pro endet am #{date}. Du behältst alle Pro-Funktionen bis dahin."
    assert html =~ "Abonnement fortsetzen"
    assert html =~ "Abrechnung verwalten"
    refute html =~ "Pro ends on"
    refute html =~ "Resume subscription"
    refute html =~ "Manage billing"
    refute html =~ "You are on Pro."
    assert has_element?(view, "[data-testid=resume-subscription]")
  end

  test "a scheduled end without a date still says Pro continues until then", %{
    conn: conn,
    user: user
  } do
    put_plan(user, %{"status" => "active", "cancel_at_period_end" => true})

    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert state(view) == "canceling"
    assert html =~ "Pro ends at the end of this period. You keep all Pro features until then."
    assert has_element?(view, "[data-testid=resume-subscription]")
  end

  test "an active plan says Pro", %{conn: conn, user: user} do
    put_plan(user, %{"status" => "active"})

    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert state(view) == "active"
    assert html =~ "You are on Pro."
    refute has_element?(view, "[data-testid=payment-failed]")
  end

  test "past due inside grace warns without a query param", %{conn: conn, user: user} do
    until = DateTime.add(DateTime.utc_now(:second), 4, :day)

    put_plan(user, %{
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(until)
    })

    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert state(view) == "past_due"
    assert has_element?(view, "[data-testid=payment-failed]")
    assert html =~ "Payment failed. Update your payment method."
    assert html =~ "Pro stays available until #{day(until)}"
    assert has_element?(view, "#plan-manage-billing", "Manage billing")
    assert hd(action_ids(html)) == "plan-portal"
    refute html =~ "You are on Pro."
    refute html =~ "You are on Free."
  end

  test "the payment-failed query is not required for the past-due banner", %{
    conn: conn,
    user: user
  } do
    until = DateTime.add(DateTime.utc_now(:second), 2, :day)

    put_plan(user, %{
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(until)
    })

    {:ok, view, _html} = live(conn, ~p"/dashboard/plan?billing=something_else")

    assert state(view) == "past_due"
    assert has_element?(view, "[data-testid=payment-failed]")
  end

  test "a failed return still warns when the plan is not past due", %{conn: conn, user: user} do
    put_plan(user, %{"status" => "active"})

    {:ok, view, html} = live(conn, ~p"/dashboard/plan?billing=payment_failed")

    assert state(view) == "active"
    assert html =~ "You are on Pro."
    assert has_element?(view, "[data-testid=payment-failed]")
    assert html =~ "Payment failed. Update your payment method."
  end

  test "after grace, Pro is paused and can be reactivated", %{conn: conn, user: user} do
    until = DateTime.add(DateTime.utc_now(:second), -1, :day)

    put_plan(user, %{
      "plan" => "free",
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(until)
    })

    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert state(view) == "paused"
    assert html =~ "Pro features are paused."
    refute html =~ "You are on Pro."
    refute html =~ "You are on Free."
    assert has_element?(view, "[data-testid=reactivate-pro]")

    assert Floki.attribute(Floki.parse_document!(html), "#plan-portal", "action") == [
             "/dashboard/plan/portal"
           ]
  end

  test "read_only and canceled are Free immediately, whatever grace_until says", %{
    conn: conn,
    user: user
  } do
    now = ~U[2026-08-01 12:00:00Z]
    freeze_clock(now)
    grace = now |> DateTime.add(4, :day) |> DateTime.to_iso8601()

    put_plan(user, %{"status" => "read_only", "grace_until" => grace})
    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert Plans.effective_plan(user.id) == :free
    assert state(view) == "paused"
    assert html =~ "Pro features are paused."
    refute html =~ "You are on Pro."
    refute html =~ "Payment failed."

    put_plan(user, %{"status" => "canceled", "grace_until" => grace, "plan" => "pro"})
    {:ok, canceled, canceled_html} = live(conn, ~p"/dashboard/plan?locale=de")

    assert Plans.effective_plan(user.id) == :free
    assert state(canceled) == "paused"
    assert canceled_html =~ "Pro-Funktionen sind pausiert."
    refute canceled_html =~ "Du nutzt Pro."
    refute canceled_html =~ "You are on Pro."
  end

  test "past due after the injected instant is Free even when grace is ahead of the wall clock",
       %{conn: conn, user: user} do
    grace = DateTime.add(DateTime.utc_now(:second), 2, :day)
    freeze_clock(DateTime.add(grace, 3600, :second))

    put_plan(user, %{
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(grace)
    })

    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert DateTime.compare(grace, DateTime.utc_now()) == :gt
    assert Plans.effective_plan(user.id) == :free
    assert state(view) == "paused"
    assert html =~ "Pro features are paused."
    refute html =~ "You are on Pro."
    refute has_element?(view, "[data-testid=payment-failed]")
  end

  test "past due inside the injected grace stays Pro and shows the banner without a query param",
       %{conn: conn, user: user} do
    grace = DateTime.add(DateTime.utc_now(:second), -1, :day)
    freeze_clock(DateTime.add(grace, -3600, :second))

    put_plan(user, %{
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(grace)
    })

    {:ok, view, html} = live(conn, ~p"/dashboard/plan?locale=de")

    assert DateTime.compare(grace, DateTime.utc_now()) == :lt
    assert Plans.effective_plan(user.id) == :pro
    assert state(view) == "past_due"
    assert has_element?(view, "[data-testid=payment-failed]")
    assert html =~ "Die Zahlung ist fehlgeschlagen. Aktualisiere deine Zahlungsmethode."
    assert html =~ "Pro bleibt verfügbar bis #{day(grace)}"
    assert html =~ "Abrechnung verwalten"
    refute html =~ "Manage billing"
    refute html =~ "billing=payment_failed"
    assert hd(action_ids(html)) == "plan-portal"
  end

  test "a payload test clock moves the plan page only while the flag is on", %{
    conn: conn,
    user: user
  } do
    wall = DateTime.utc_now(:second)
    grace = DateTime.add(wall, 3, :day)
    clock = DateTime.add(grace, 1, :day)

    with_test_clock(false)

    put_plan(user, %{
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(grace),
      "frozen_time" => DateTime.to_unix(clock)
    })

    {:ok, still_pro, _html} = live(conn, ~p"/dashboard/plan")
    assert state(still_pro) == "past_due"
    assert Plans.effective_plan(user.id) == :pro

    with_test_clock(true)

    put_plan(user, %{
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(grace),
      "frozen_time" => DateTime.to_unix(clock)
    })

    {:ok, restricted, restricted_html} = live(conn, ~p"/dashboard/plan")
    assert Plans.effective_plan(user.id) == :free
    assert state(restricted) == "paused"
    assert restricted_html =~ "Pro features are paused."

    with_test_clock(false)
    Plans.invalidate(user.id)
    {:ok, production, _html} = live(conn, ~p"/dashboard/plan")
    assert state(production) == "past_due"
    assert Plans.effective_plan(user.id) == :pro
  end

  test "the overview banner links to manage billing only while grace is open", %{
    conn: conn,
    user: user
  } do
    with_config(:tymeslot, plans_enabled: true)
    mount_plan_notice()

    grace = DateTime.add(DateTime.utc_now(:second), 2, :day)

    put_plan(user, %{
      "status" => "past_due",
      "grace_until" => DateTime.to_iso8601(grace)
    })

    {:ok, view, html} = live(conn, ~p"/dashboard/overview")
    assert html =~ "A payment is past due. Update billing to keep Pro."
    assert has_element?(view, "[data-testid=plan-notice-manage-billing]", "Manage billing")

    freeze_clock(DateTime.add(grace, 60, :second))
    {:ok, closed, closed_html} = live(conn, ~p"/dashboard/overview")
    refute closed_html =~ "A payment is past due."
    refute has_element?(closed, "[data-testid=plan-notice-manage-billing]")

    freeze_clock(DateTime.add(grace, -3600, :second))
    {:ok, german, german_html} = live(conn, ~p"/dashboard/overview?locale=de")
    german_copy = "Eine Zahlung ist überfällig. Aktualisiere die Abrechnung, um Pro zu behalten."
    assert german_html =~ german_copy

    assert has_element?(
             german,
             "[data-testid=plan-notice-manage-billing]",
             "Abrechnung verwalten"
           )

    refute german_html =~ "A payment is past due."
    refute german_html =~ "Manage billing"
  end

  test "an unpaid plan is paused the same way", %{conn: conn, user: user} do
    put_plan(user, %{"plan" => "free", "status" => "unpaid"})

    {:ok, view, html} = live(conn, ~p"/dashboard/plan")

    assert state(view) == "paused"
    assert html =~ "Pro features are paused."
    assert has_element?(view, "[data-testid=reactivate-pro]")
  end

  test "checkout and billing are submit buttons a pointer click can press", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/dashboard/plan")
    doc = Floki.parse_document!(html)

    # The section used to be wrapped in `display: contents`. A real pointer
    # click then hit the parent, so Playwright's locator.click() never fired
    # the button. element.click() still did.
    refute html =~ ~s(class="contents")

    for id <- ["plan-checkout-month-form", "plan-checkout-year-form", "plan-portal"] do
      form = Floki.find(doc, "#" <> id)
      assert Floki.attribute(form, "method") == ["post"]
      assert Floki.find(form, "label") == []
      assert Floki.find(form, "input[name=_csrf_token]") != []
      [token] = Floki.attribute(form, "input[name=_csrf_token]", "value")
      assert token != ""
    end

    assert Floki.attribute(doc, "#plan-checkout-month-form", "action") == [
             "/dashboard/plan/checkout"
           ]

    assert Floki.attribute(doc, "#plan-checkout-year-form", "action") == [
             "/dashboard/plan/checkout"
           ]

    assert Floki.attribute(doc, "#plan-portal", "action") == ["/dashboard/plan/portal"]

    assert Floki.attribute(doc, "#plan-checkout-month", "type") == ["submit"]
    assert Floki.attribute(doc, "#plan-checkout-month", "name") == ["interval"]
    assert Floki.attribute(doc, "#plan-checkout-month", "value") == ["month"]
    assert Floki.attribute(doc, "#plan-checkout-month", "disabled") == []

    assert Floki.attribute(doc, "#plan-checkout-year", "value") == ["year"]
    assert Floki.attribute(doc, "#plan-manage-billing", "type") == ["submit"]
    assert Floki.attribute(doc, "#plan-manage-billing", "disabled") == []

    refute html =~ ~s(phx-click="checkout")
    refute html =~ ~s(phx-click="portal")
    assert has_element?(view, "#plan-manage-billing[data-testid=manage-billing]")
  end

  defp state(view), do: view |> element("#plan-state") |> render() |> plan_state()

  defp plan_state(html) do
    html
    |> Floki.parse_fragment!()
    |> Floki.attribute("data-plan-state")
    |> hd()
  end

  defp put_plan(user, attrs) do
    data =
      Map.merge(
        %{
          "external_user_id" => "booking:#{user.id}",
          "plan" => "pro",
          "status" => "active"
        },
        attrs
      )

    assert {:ok, _entitlement} = Plans.upsert_entitlement(%{"version" => 1, "data" => data})
  end

  defp day(dt), do: Calendar.strftime(dt, "%Y-%m-%d")

  defp action_ids(html) do
    html
    |> Floki.parse_document!()
    |> Floki.find("#plan-actions form")
    |> Floki.attribute("id")
  end

  defp with_test_clock(enabled) do
    plans = Application.get_env(:tymeslot, :plans, [])
    with_config(:tymeslot, plans: Keyword.put(plans, :billing_test_clock, enabled))
  end

  defp mount_plan_notice do
    original = Application.get_env(:tymeslot, :dashboard_notice_components, [])
    Application.put_env(:tymeslot, :dashboard_notice_components, [PlanNoticeComponent])

    on_exit(fn ->
      Application.put_env(:tymeslot, :dashboard_notice_components, original)
    end)
  end
end
