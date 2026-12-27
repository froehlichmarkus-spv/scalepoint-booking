defmodule TymeslotWeb.RootRedirectControllerTest do
  use TymeslotWeb.ConnCase, async: true
  @moduletag :utils

  alias Tymeslot.AuthTestHelpers
  alias Tymeslot.Factory
  alias TymeslotWeb.LegalUrls

  describe "GET /" do
    test "redirects to dashboard if user is logged in", %{conn: conn} do
      user = Factory.insert(:user)
      conn = conn |> AuthTestHelpers.log_in_user(user) |> get(~p"/")

      assert redirected_to(conn) == "/dashboard"
    end

    test "renders the public ScalePoint Booking landing page if unauthenticated", %{conn: conn} do
      conn = get(conn, ~p"/")
      body = html_response(conn, 200)

      assert body =~ "ScalePoint Booking"
      refute body =~ "BookDesk24"
      assert body =~ ~s(<main id="main">)
      assert body =~ "booking-hero.jpg"
      assert body =~ ~s(href="/auth/signup")
      assert body =~ ~s(href="#{LegalUrls.terms()}")
      assert body =~ ~s(href="#{LegalUrls.privacy()}")
    end

    test "serves the same public landing page as GET /bookdesk24", %{conn: conn} do
      root = conn |> get(~p"/") |> html_response(200)
      marketing = build_conn() |> get(~p"/bookdesk24") |> html_response(200)

      assert root =~ "ScalePoint Booking"
      assert marketing =~ "ScalePoint Booking"
      refute root =~ "BookDesk24"
      refute marketing =~ "BookDesk24"
      assert root =~ ~s(href="#{LegalUrls.terms()}")
      assert marketing =~ ~s(href="#{LegalUrls.terms()}")
      assert root =~ ~s(href="#{LegalUrls.privacy()}")
      assert marketing =~ ~s(href="#{LegalUrls.privacy()}")
      assert root =~ ~s(href="/auth/signup")
      assert marketing =~ ~s(href="/auth/signup")
    end
  end

  describe "GET /bookdesk24" do
    test "continues to return the public marketing page", %{conn: conn} do
      body = conn |> get(~p"/bookdesk24") |> html_response(200)

      assert body =~ "ScalePoint Booking"
      refute body =~ "BookDesk24"
      assert body =~ ~s(href="#{LegalUrls.privacy()}")
      assert body =~ ~s(href="#{LegalUrls.terms()}")
    end
  end
end
