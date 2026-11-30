defmodule TymeslotWeb.Dashboard.PlanLiveTest do
  use TymeslotWeb.ConnCase, async: true

  @moduletag :live
  @moduletag :payments

  import Phoenix.LiveViewTest
  import Tymeslot.AuthTestHelpers
  import Tymeslot.Factory

  alias Tymeslot.Plans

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
    refute html =~ "You are on Pro."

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
end
