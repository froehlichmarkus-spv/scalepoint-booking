defmodule Tymeslot.Emails.Templates.AccountEmailContractTest do
  @moduledoc """
  Every account email template returns the complete email: addressed,
  subject set, both parts rendered, all in the recipient's own locale.
  """

  use Tymeslot.DataCase, async: true

  @moduletag :emails
  @moduletag :auth

  alias Tymeslot.Emails.Templates.{
    AccountDeletionNotice,
    AccountInvitation,
    EmailChangeConfirmed,
    EmailChangeNotification,
    EmailChangeVerification,
    EmailVerification,
    NoPasswordToReset,
    PasswordReset,
    SignupAttemptNotice,
    SocialSignupConfirmation
  }

  @url "https://example.com/link"
  @at ~U[2026-10-17 09:00:00Z]

  defp user(locale),
    do: %{id: nil, email: "ada@example.com", name: "Ada", locale: locale, provider: "google"}

  # {template call, recipient address, English subject, German subject}
  defp cases do
    [
      {&EmailVerification.render(&1, @url), "ada@example.com", "Verify your email address",
       "Bestätige deine E-Mail-Adresse"},
      {&PasswordReset.render(&1, @url), "ada@example.com", "Reset your password",
       "Passwort zurücksetzen"},
      {&AccountInvitation.render(&1, @url), "ada@example.com",
       "You're invited to Growth OS Booking", "Du bist zu Growth OS Booking eingeladen"},
      {&NoPasswordToReset.render(&1, @url), "ada@example.com",
       "Your Growth OS Booking account has no password",
       "Dein Growth OS Booking-Konto hat kein Passwort"},
      {&SignupAttemptNotice.render(&1, @url, @url), "ada@example.com",
       "You already have a Growth OS Booking account",
       "Du hast bereits ein Growth OS Booking-Konto"},
      {&AccountDeletionNotice.render(&1, @at, @url), "ada@example.com",
       "Your Growth OS Booking account is scheduled for deletion",
       "Dein Growth OS Booking-Konto ist zur Löschung vorgemerkt"},
      {&AccountDeletionNotice.render(&1, @at, nil), "ada@example.com",
       "Your Growth OS Booking account has been deleted",
       "Dein Growth OS Booking-Konto wurde gelöscht"},
      {&SocialSignupConfirmation.render(&1, "github", @url), "ada@example.com",
       "Confirm your email to finish signing up",
       "Bestätige deine E-Mail-Adresse, um die Registrierung abzuschließen"},
      {&EmailChangeVerification.render(&1, "new@example.com", @url), "new@example.com",
       "Verify your new email address", "Bestätige deine neue E-Mail-Adresse"},
      {&EmailChangeNotification.render(&1, "new@example.com", @at), "ada@example.com",
       "⚠️ Email Change Request - Security Alert",
       "⚠️ Anfrage zur E-Mail-Änderung – Sicherheitswarnung"},
      {&EmailChangeConfirmed.render(:old, &1, "ada@example.com", "new@example.com", @at),
       "ada@example.com", "Email Address Changed - Growth OS Booking Account",
       "E-Mail-Adresse geändert – Growth OS Booking-Konto"},
      {&EmailChangeConfirmed.render(:new, &1, "ada@example.com", "new@example.com", @at),
       "new@example.com", "Email Address Changed Successfully",
       "E-Mail-Adresse erfolgreich geändert"}
    ]
  end

  test "each template addresses the email and sets its subject and both parts" do
    for {render, to, subject, _de} <- cases() do
      email = render.(user("en"))

      assert email.to == [{"Ada", to}], subject
      assert email.subject == subject
      assert email.html_body =~ "<html"
      assert email.text_body =~ "Ada"
    end
  end

  test "each template renders subject and body in the recipient's locale" do
    for {render, _to, subject, de_subject} <- cases() do
      english = render.(user("en"))
      german = render.(user("de"))

      assert german.subject == de_subject, subject
      refute german.text_body == english.text_body
      refute german.html_body == english.html_body
    end
  end
end
