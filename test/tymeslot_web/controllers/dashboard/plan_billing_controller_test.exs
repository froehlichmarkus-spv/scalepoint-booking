defmodule TymeslotWeb.Dashboard.PlanBillingControllerTest do
  use TymeslotWeb.ConnCase, async: false

  @moduletag :payments

  import Mox
  import Tymeslot.AuthTestHelpers
  import Tymeslot.ConfigTestHelpers
  import Tymeslot.Factory

  alias Phoenix.Flash
  alias Tymeslot.Plans.BillingClient.HTTP

  setup do
    setup_config(:tymeslot,
      billing_client: Tymeslot.Plans.BillingClient.Fake,
      billing_fake_result: :ok
    )

    user = insert(:user, onboarding_completed_at: DateTime.utc_now(:second))
    insert(:profile, user: user)
    %{user: user}
  end

  test "checkout redirects to the billing page for the chosen interval", %{conn: conn, user: user} do
    conn = conn |> log_in_user(user) |> post("/dashboard/plan/checkout", %{"interval" => "year"})

    assert redirected_to(conn, 302) == "https://checkout.test/year"
  end

  test "the portal session returns to the absolute plan page", %{conn: conn, user: user} do
    conn = conn |> log_in_user(user) |> post("/dashboard/plan/portal")

    uri = URI.parse(redirected_to(conn, 302))
    assert uri.scheme == "https"
    assert uri.host == "portal.test"

    assert URI.decode_query(uri.query)["return_url"] ==
             "https://book.scalepoint-ventures.com/dashboard/plan"
  end

  test "an insecure billing url is not followed", %{conn: conn, user: user} do
    with_config(:tymeslot, billing_fake_result: :insecure)

    conn = conn |> log_in_user(user) |> post("/dashboard/plan/portal")

    assert redirected_to(conn) == "/dashboard/plan"
    refute redirected_to(conn) =~ "evil.example"
  end

  test "a billing failure stays on the plan page", %{conn: conn, user: user} do
    with_config(:tymeslot, billing_fake_result: :error)

    conn = conn |> log_in_user(user) |> post("/dashboard/plan/checkout", %{"interval" => "month"})

    assert redirected_to(conn) == "/dashboard/plan"
    assert Flash.get(conn.assigns.flash, :error) =~ "ScalePoint Booking"
  end

  test "a noop checkout stays on the plan page", %{conn: conn, user: user} do
    with_config(:tymeslot, billing_fake_result: :noop)

    conn = conn |> log_in_user(user) |> post("/dashboard/plan/checkout", %{"interval" => "month"})

    assert redirected_to(conn) == "/dashboard/plan"
    refute Flash.get(conn.assigns.flash, :error)
  end

  test "an unknown interval does not open checkout", %{conn: conn, user: user} do
    conn = conn |> log_in_user(user) |> post("/dashboard/plan/checkout", %{"interval" => "week"})

    assert redirected_to(conn) == "/dashboard/plan"
    refute redirected_to(conn) =~ "checkout.test"
  end

  test "the form token is required when CSRF protection is on", %{conn: conn, user: user} do
    page =
      conn
      |> log_in_user(user)
      |> get("/dashboard/plan")

    html = html_response(page, 200)
    [_match, token] = Regex.run(~r/name="_csrf_token" value="([^"]+)"/, html)

    refused =
      page
      |> recycle()
      |> put_private(:plug_skip_csrf_protection, false)
      |> post("/dashboard/plan/checkout", %{"interval" => "month"})

    assert redirected_to(refused) == "/"
    refute redirected_to(refused) =~ "checkout.test"

    accepted =
      page
      |> recycle()
      |> put_private(:plug_skip_csrf_protection, false)
      |> post("/dashboard/plan/checkout", %{"interval" => "month", "_csrf_token" => token})

    assert redirected_to(accepted, 302) == "https://checkout.test/month"
  end

  describe "error flashes are entirely in the user's language" do
    setup :verify_on_exit!

    test "checkout and the portal stay in the saved language when billing is down", %{conn: conn} do
      with_config(:tymeslot, billing_fake_result: :error)

      for {locale, present, absent} <- down_copy() do
        user = plan_user(locale)

        for {path, params} <- plan_posts() do
          failed = post_plan(conn, user, other_language(locale), path, params)

          assert redirected_to(failed) == "/dashboard/plan"
          assert_one_language(Flash.get(failed.assigns.flash, :error), present, absent)
        end
      end
    end

    test "an en-GB checkout that billing refuses is English only", %{conn: conn, user: user} do
      connected_billing()
      expect_billing_refusal()

      failed =
        conn
        |> log_in_user(user)
        |> put_req_header("accept-language", "en-GB,en;q=0.8")
        |> post("/dashboard/plan/checkout", %{"interval" => "month"})

      assert redirected_to(failed) == "/dashboard/plan"
      assert Flash.get(failed.assigns.flash, :error) == "That didn't work. Try again."
    end

    test "checkout and the portal stay in the saved language when a healthy call fails", %{
      conn: conn
    } do
      connected_billing()

      for {locale, present, absent} <- refused_copy() do
        user = plan_user(locale)

        for {path, params} <- plan_posts() do
          expect_billing_refusal()
          failed = post_plan(conn, user, other_language(locale), path, params)

          assert redirected_to(failed) == "/dashboard/plan"
          assert Flash.get(failed.assigns.flash, :error) == present
          refute Flash.get(failed.assigns.flash, :error) =~ absent
        end
      end
    end
  end

  defp plan_posts do
    [
      {"/dashboard/plan/checkout", %{"interval" => "month"}},
      {"/dashboard/plan/portal", %{}}
    ]
  end

  defp down_copy do
    [
      {"en", "ScalePoint Booking billing is not connected yet", "noch nicht da"},
      {"de", "Die Abrechnung von ScalePoint Booking ist noch nicht da", "not connected yet"}
    ]
  end

  defp refused_copy do
    [
      {"en", "That didn't work. Try again.", "nicht geklappt"},
      {"de", "Das hat nicht geklappt. Versuch es noch einmal.", "That didn't work"}
    ]
  end

  defp other_language("en"), do: "de-DE,de;q=0.9"
  defp other_language("de"), do: "en-GB,en;q=0.9"

  defp plan_user(locale) do
    user = insert(:user, locale: locale, onboarding_completed_at: DateTime.utc_now(:second))
    insert(:profile, user: user)
    user
  end

  defp post_plan(conn, user, accept_language, path, params) do
    conn
    |> log_in_user(user)
    |> put_req_header("accept-language", accept_language)
    |> post(path, params)
  end

  defp assert_one_language(message, present, absent) do
    assert message =~ present
    refute message =~ absent
    refute message =~ "That didn't work. Try again. Das"
    refute message =~ "Das hat nicht geklappt. Versuch es noch einmal. That"
  end

  defp connected_billing do
    plans = Application.get_env(:tymeslot, :plans, [])

    with_config(:tymeslot,
      billing_client: HTTP,
      plans:
        Keyword.merge(plans,
          billing_url: "https://billing.test",
          billing_api_key: "test-key"
        )
    )
  end

  defp expect_billing_refusal do
    expect(Tymeslot.HTTPClientMock, :request, 2, fn method, url, _body, _headers, _opts ->
      cond do
        method == :get and String.ends_with?(url, "/healthz") ->
          {:ok, %{status: 200, body: ""}}

        method == :post ->
          {:ok, %{status: 502, body: ""}}

        true ->
          {:error, :unexpected}
      end
    end)
  end
end
