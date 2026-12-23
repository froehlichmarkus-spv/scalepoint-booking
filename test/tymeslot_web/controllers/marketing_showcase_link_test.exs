defmodule TymeslotWeb.MarketingShowcaseLinkTest do
  @moduledoc """
  The public ScalePoint Booking page links the demo booking page when, and only when,
  an enabled brand is marked `showcase`. The link follows the brand's
  username, so it cannot point at a page that is not there.
  """

  use TymeslotWeb.ConnCase, async: false
  @moduletag :marketing
  @moduletag :controllers

  alias Tymeslot.Test.ShowcaseBrand

  test "the demo button links the showcase page", %{conn: conn} do
    ShowcaseBrand.install()

    body = conn |> get(~p"/growth-os-booking") |> html_response(200)

    assert body =~ ~s(href="/#{ShowcaseBrand.username()}")
    assert body =~ "See a booking page"
    assert body =~ ~s(href="/auth/signup")
  end

  test "a brand with showcase switched off adds no demo button", %{conn: conn} do
    ShowcaseBrand.install(showcase: false)

    body = conn |> get(~p"/growth-os-booking") |> html_response(200)

    refute body =~ "See a booking page"
  end
end
