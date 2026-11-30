defmodule TymeslotWeb.Dashboard.PlanBillingControllerTest do
  use TymeslotWeb.ConnCase, async: false

  @moduletag :payments

  import Tymeslot.AuthTestHelpers
  import Tymeslot.ConfigTestHelpers
  import Tymeslot.Factory

  alias Phoenix.Flash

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
    assert Flash.get(conn.assigns.flash, :error) =~ "BookDesk24"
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
end
