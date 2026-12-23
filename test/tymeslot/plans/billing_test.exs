defmodule Tymeslot.Plans.BillingTest do
  use ExUnit.Case, async: true

  @moduledoc """
  The dashboard talks to billing through one module. Failure sentences follow
  the current locale, and a sentence is only one language.
  """

  @moduletag :payments
  @moduletag :unit

  alias Tymeslot.Plans.Billing
  alias TymeslotWeb.ErrorHTML

  test "an unreachable billing service is one language, with the product and the support address" do
    for {locale, sentence, other} <- [
          {"en", "ScalePoint Booking billing is not connected yet", "noch nicht da"},
          {"de", "Die Abrechnung von ScalePoint Booking ist noch nicht da", "not connected yet"}
        ] do
      message =
        Gettext.with_locale(TymeslotWeb.Gettext, locale, fn -> Billing.unavailable_message() end)

      assert message =~ "ScalePoint Booking"
      assert message =~ ErrorHTML.support_email()
      assert message =~ sentence
      refute message =~ other
      refute message =~ "Sie "
    end
  end

  test "checkout returns to the public welcome page and a query-free cancel url" do
    urls = Billing.checkout_urls()
    assert urls.success == "https://book.scalepoint-ventures.com/welcome?checkout=success"
    assert urls.cancel == "https://book.scalepoint-ventures.com/dashboard/plan"
    assert Billing.portal_return_url() == "https://book.scalepoint-ventures.com/dashboard/plan"
  end

  test "a failed checkout or portal call is one language" do
    for {locale, sentence, other} <- [
          {"en", "That didn't work. Try again.", "nicht geklappt"},
          {"de", "Das hat nicht geklappt. Versuch es noch einmal.", "That didn't work"}
        ] do
      message =
        Gettext.with_locale(TymeslotWeb.Gettext, locale, fn -> Billing.action_failed_message() end)

      assert message == sentence
      refute message =~ other
    end
  end

  test "a failed pro-rata charge is explained in the current language" do
    for {locale, sentence, other} <- [
          {"en", "Payment didn't go through. Update your card in billing.",
           "nicht durchgegangen"},
          {"de",
           "Die Zahlung ist nicht durchgegangen. Aktualisiere deine Karte in der Abrechnung.",
           "didn't go through"}
        ] do
      message =
        Gettext.with_locale(TymeslotWeb.Gettext, locale, fn ->
          Billing.payment_failed_message()
        end)

      assert message == sentence
      refute message =~ other
      refute message =~ "Sie "
    end
  end

  test "a session that cannot open uses the unavailable sentence until billing is healthy" do
    Gettext.with_locale(TymeslotWeb.Gettext, "en", fn ->
      assert Billing.session_failure_message() == Billing.unavailable_message()
      refute Billing.session_failure_message() =~ "Versuch"
    end)
  end
end
