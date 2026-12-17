defmodule Tymeslot.Emails.AttendeeLocaleFallbackTest do
  @moduledoc """
  Booking mail uses the booker's stored language, then the host's, then English.
  """

  # async: false: the booking pages' fallback locale is global configuration.
  use Tymeslot.DataCase, async: false

  @moduletag :emails
  @moduletag :i18n

  import Tymeslot.ConfigTestHelpers
  import Tymeslot.EmailTestHelpers

  alias Tymeslot.Emails.RecipientLocale
  alias Tymeslot.Emails.Templates.AppointmentCancellation

  setup do
    with_config(:tymeslot, :booking_default_locale, "de")
    :ok
  end

  describe "RecipientLocale.attendee_locale/1" do
    test "keeps a supported attendee locale" do
      assert RecipientLocale.attendee_locale(%{attendee_locale: "fr"}) == "fr"
    end

    test "uses the host when the booker stored nothing" do
      assert RecipientLocale.attendee_locale(%{attendee_locale: nil, organizer_locale: "de"}) ==
               "de"

      assert RecipientLocale.attendee_locale(%{organizer_locale: "de"}) == "de"
    end

    test "falls back to English when neither the booker nor the host has a language" do
      assert RecipientLocale.attendee_locale(%{attendee_locale: nil}) == "en"
      assert RecipientLocale.attendee_locale(%{}) == "en"

      assert RecipientLocale.attendee_locale(%{attendee_locale: "xx", organizer_locale: "zz"}) ==
               "en"
    end
  end

  test "a cancellation to an attendee of unknown language is in the host's language" do
    details = build_appointment_details(%{attendee_locale: nil, organizer_locale: "de"})
    email = AppointmentCancellation.render(:attendee, "a@b.com", details)

    assert email.subject =~ "Termin abgesagt"
  end

  test "a cancellation with no stored language and no host language is English" do
    details = build_appointment_details(%{attendee_locale: nil, organizer_locale: nil})
    email = AppointmentCancellation.render(:attendee, "a@b.com", details)

    refute email.subject =~ "Termin abgesagt"
    assert email.html_body =~ ~s(lang="en")
  end
end
