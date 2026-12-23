defmodule TymeslotWeb.MarketingControllerTest do
  use TymeslotWeb.ConnCase, async: true
  @moduletag :marketing
  @moduletag :controllers

  @moduletag :marketing

  test "the public page shows the hero, the caption, and the real fee", %{conn: conn} do
    conn = get(conn, ~p"/growth-os-booking")
    body = html_response(conn, 200)

    assert body =~ "booking-hero.jpg"
    assert body =~ ~s(<main id="main">)
    assert body =~ ~s(srcset="/images/marketing/booking-hero-640.avif 640w)
    assert body =~ ~s(type="image/webp")
    assert body =~ "Illustrative image, generated for ScalePoint. Not a customer."
    assert body =~ "0%"
    assert body =~ "data-gos-count"
    assert body =~ ~s(fetchpriority="high")
    refute body =~ ~s(fetchpriority="high" data-gos-reveal)
  end

  test "the public page footer links all four legal pages", %{conn: conn} do
    body = conn |> get(~p"/growth-os-booking") |> html_response(200)

    for page <- ~w(terms privacy dpa notice) do
      assert body =~ ~s(href="https://scalepoint-ventures.com/growthos/legal/#{page}")
    end

    refute body =~ "/legal/imprint"
  end

  test "the public page language follows the browser, and a choice overrides it", %{conn: conn} do
    german =
      conn
      |> put_req_header("accept-language", "de-DE,de;q=0.9")
      |> get(~p"/growth-os-booking")
      |> html_response(200)

    assert german =~ ~s(<html lang="de")
    assert german =~ ~s(hreflang="de")

    french =
      build_conn()
      |> put_req_header("accept-language", "fr-FR,fr;q=0.9")
      |> get(~p"/growth-os-booking")
      |> html_response(200)

    assert french =~ ~s(<html lang="en")

    chosen =
      build_conn()
      |> put_req_cookie("bd_locale", "de")
      |> put_req_header("accept-language", "en-US")
      |> get(~p"/growth-os-booking")
      |> html_response(200)

    assert chosen =~ ~s(<html lang="de")
  end

  test "the public page links no demo booking page while no brand is marked showcase", %{
    conn: conn
  } do
    body = conn |> get(~p"/growth-os-booking") |> html_response(200)

    refute body =~ ~s(href="/nordlicht")
    refute body =~ "See a booking page"
    assert body =~ ~s(href="/auth/signup")
  end

  test "the previous /bookdesk24 path still serves the public page", %{conn: conn} do
    body = conn |> get(~p"/bookdesk24") |> html_response(200)

    assert body =~ "<title>ScalePoint Booking</title>"
    assert body =~ "ScalePoint Booking"
    refute body =~ "BookDesk24"
  end

  test "the public page names ScalePoint Booking", %{conn: conn} do
    body = conn |> get(~p"/scalepoint-booking") |> html_response(200)

    assert body =~ "<title>ScalePoint Booking</title>"
    assert body =~ ~s(<p class="pill">ScalePoint Booking</p>)
  end

  test "the previous /growth-os-booking path still serves the public page", %{conn: conn} do
    body = conn |> get(~p"/growth-os-booking") |> html_response(200)

    assert body =~ "<title>ScalePoint Booking</title>"
    assert body =~ "ScalePoint Booking"
  end
end
