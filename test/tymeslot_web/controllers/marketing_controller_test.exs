defmodule TymeslotWeb.MarketingControllerTest do
  use TymeslotWeb.ConnCase, async: true
  @moduletag :marketing
  @moduletag :controllers

  @moduletag :marketing

  test "the public page shows the hero, the caption, and the real fee", %{conn: conn} do
    conn = get(conn, ~p"/bookdesk24")
    body = html_response(conn, 200)

    assert body =~ "booking-hero.jpg"
    assert body =~ "Illustrative image, generated for ScalePoint. Not a customer."
    assert body =~ "0%"
    assert body =~ "data-gos-count"
    assert body =~ ~s(fetchpriority="high")
    refute body =~ ~s(fetchpriority="high" data-gos-reveal)
  end

  test "the public page footer links all four legal pages", %{conn: conn} do
    body = conn |> get(~p"/bookdesk24") |> html_response(200)

    for page <- ~w(terms privacy dpa notice) do
      assert body =~ ~s(href="https://scalepoint-ventures.com/growthos/legal/#{page}")
    end

    refute body =~ "/legal/imprint"
  end

  test "the public page links no demo booking page while no brand is marked showcase", %{
    conn: conn
  } do
    body = conn |> get(~p"/bookdesk24") |> html_response(200)

    refute body =~ ~s(href="/nordlicht")
    refute body =~ "See a booking page"
    assert body =~ ~s(href="/auth/signup")
  end
end
