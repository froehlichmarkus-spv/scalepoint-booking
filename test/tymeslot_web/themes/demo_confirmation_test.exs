defmodule TymeslotWeb.Themes.DemoConfirmationTest do
  @moduledoc """
  A demo booking's confirmation must not claim that mail went out. Every
  shipped theme says nothing was sent and offers a link to create a real
  page. A booking that is not a demo keeps the address it was sent to and
  the line that points at that email.
  """
  use TymeslotWeb.ConnCase, async: false

  @moduletag :themes

  import Phoenix.LiveViewTest
  import Tymeslot.Factory

  alias Tymeslot.Test.ShowcaseBrand
  alias Tymeslot.ThemeCustomizations.Tokens
  alias TymeslotWeb.Themes.Core.ThemeInfo
  alias TymeslotWeb.ThemeTestMatrix

  @demo_copy [
    "This was a demo booking. Nothing was sent.",
    "With your own ScalePoint Booking page, your guest gets a confirmation email here.",
    "Create your booking page"
  ]

  @address_copy ["Sent to", "Confirmation sent to"]

  @inbox_copy ["Check your email", "Check your confirmation email"]

  @sent_copy [
    "Sent to",
    "Confirmation sent to",
    "Check your email",
    "Check your confirmation email",
    "Your request email has a link to withdraw it"
  ]

  setup do
    ShowcaseBrand.install()
    :ok
  end

  for theme <- ThemeTestMatrix.all() do
    describe "#{theme.name} confirmation" do
      test "a demo booking says nothing was sent and links to signup" do
        html = render_theme(unquote(theme.id), demo_assigns())

        for line <- @demo_copy, do: assert(html =~ line)
        assert html =~ ~s(href="/auth/signup")
        assert html =~ ~s(data-testid="demo-confirmation")

        for line <- @sent_copy do
          refute html =~ line, "demo confirmation still says #{inspect(line)}"
        end

        refute html =~ "guest@example.com"
      end

      test "an ordinary booking still names the address the mail went to" do
        html = render_theme(unquote(theme.id), ordinary_assigns())

        assert html =~ "guest@example.com"
        assert Enum.any?(@address_copy, &(html =~ &1))
        assert Enum.any?(@inbox_copy, &(html =~ &1))

        for line <- @demo_copy, do: refute(html =~ line)
        refute html =~ ~s(data-testid="demo-signup")
      end
    end
  end

  defp render_theme(theme_id, assigns) do
    component = ThemeInfo.get_live_view_module(theme_id).__journey__().outcomes.confirmation
    render_component(component, assigns)
  end

  defp demo_assigns do
    Map.put(
      base_assigns(),
      :organizer_profile,
      build(:profile, username: ShowcaseBrand.username())
    )
  end

  defp ordinary_assigns, do: base_assigns()

  defp base_assigns do
    %{
      id: "confirmation-step",
      locale: "en",
      duration: "30-minutes",
      username_context: "hostuser",
      selected_date: "2026-09-10",
      selected_time: "10:00",
      user_timezone: "UTC",
      email: "guest@example.com",
      guest_emails: [],
      name: "Alice",
      organizer_profile: build(:profile, full_name: "Jane Organizer"),
      meeting_type: build(:meeting_type, requires_approval: false),
      meeting_status: :confirmed,
      meeting_uid: "abc123",
      seat_calendar_url: nil,
      custom_fields_snapshot: [],
      custom_field_answers: %{},
      is_rescheduling: false,
      theme_tokens: %Tokens{},
      journey: nil,
      current_state: :confirmation
    }
  end
end
