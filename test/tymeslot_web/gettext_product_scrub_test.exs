defmodule TymeslotWeb.GettextProductScrubTest do
  use ExUnit.Case, async: false

  @moduletag :i18n

  use Gettext, backend: TymeslotWeb.Gettext

  alias Tymeslot.Brands

  test "the house brand shows ScalePoint Booking instead of the old product name" do
    Brands.bind(nil)

    assert dgettext("onboarding", "Welcome to your Tymeslot dashboard") ==
             "Welcome to your ScalePoint Booking dashboard"
  end

  test "a tenant name replaces the old product name" do
    brand = Brands.neutral_default()
    Brands.bind(%{brand | name: "Acme", house_brand: false, product_name: nil})

    assert dgettext("onboarding", "Welcome to your Tymeslot dashboard") ==
             "Welcome to your Acme dashboard"
  end

  test "a tenant named ScalePoint Booking keeps a single product name" do
    brand = Brands.neutral_default()
    Brands.bind(%{brand | name: "ScalePoint Booking", house_brand: false, product_name: nil})

    assert Brands.scrub("With your own ScalePoint Booking page") ==
             "With your own ScalePoint Booking page"

    refute Brands.scrub("With your own ScalePoint Booking page") =~ "Booking Booking"
  end
end
