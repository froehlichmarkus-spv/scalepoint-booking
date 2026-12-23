defmodule TymeslotWeb.Live.Scheduling.StudioDemoCopyTest do
  @moduledoc """
  The public demo page (`/studio`) stores its meeting type in English and
  shows it through gettext. German renders the catalogue wording, including
  the question on the chosen type. The language menu writes the same
  `bd_locale` cookie the sign-in and marketing pages read.
  """

  use TymeslotWeb.LiveCase, async: false

  @moduletag :i18n
  @moduletag :live
  @moduletag :scheduling

  import Tymeslot.Factory

  alias Ecto.UUID
  alias Tymeslot.CustomFields.FieldDefinition
  alias Tymeslot.Infrastructure.AvailabilityCache
  alias Tymeslot.MeetingTypes.LocationOption
  alias Tymeslot.Security.RateLimiter
  alias Tymeslot.Test.ShowcaseBrand
  alias TymeslotWeb.BookingDriver

  @timezone "Europe/Berlin"
  @description "A short first conversation. See how a guest picks a time."
  @question "What would you like to talk about?"
  @description_de "Ein kurzes erstes Gespräch. Schau dir an, wie ein Gast eine Zeit wählt."
  @question_de "Worüber möchtest du sprechen?"

  setup do
    RateLimiter.clear_all()
    AvailabilityCache.clear_all()
    ShowcaseBrand.install(username: "studio", name: "ScalePoint Booking")
    organiser()
    :ok
  end

  test "German /studio uses the demo catalogue, and the menu cookie reaches auth and marketing",
       %{conn: conn} do
    {:ok, view, _html} = live(conn, "/studio?timezone=#{@timezone}")

    view |> element("#language-switcher-dropdown > button") |> render_click()

    assert {:error, {:redirect, %{to: path}}} =
             view |> element("button[phx-value-locale=de]") |> render_click()

    assert path =~ "locale=de"

    conn = get(build_conn(), path)
    html = html_response(conn, 200)
    cookie = conn.resp_cookies["bd_locale"]

    assert cookie.value == "de"
    assert cookie.path == "/"
    assert cookie.http_only == false
    assert cookie.same_site == "Lax"
    assert cookie.max_age == 60 * 60 * 24 * 400

    refute html =~ "Intro call"
    refute html =~ "Video call"
    refute html =~ "A short first conversation"
    refute html =~ @question
    assert html =~ "Kennenlerngespräch"
    assert html =~ "Videoanruf"
    assert html =~ @description_de

    {:ok, view, _html} = live(conn)
    BookingDriver.choose_meeting_type(view, "intro")
    BookingDriver.pick_first_slot(view)
    asked = render(view)

    assert asked =~ @question_de
    refute asked =~ @question

    carry = [
      {"/auth/login", "Willkommen zurück!"},
      {"/auth/signup", "Registrieren"},
      {"/bookdesk24", "Eine Zeit, die wirklich frei ist."}
    ]

    for {route, needle} <- carry do
      body =
        build_conn()
        |> put_req_cookie("bd_locale", "de")
        |> put_req_header("accept-language", "en-US,en;q=0.8")
        |> get(route)
        |> html_response(200)

      assert body =~ needle
    end
  end

  test "English /studio keeps the stored demo wording", %{conn: conn} do
    conn = get(conn, "/studio?locale=en&timezone=#{@timezone}")
    html = html_response(conn, 200)

    assert conn.resp_cookies["bd_locale"].value == "en"
    assert html =~ "Intro call"
    assert html =~ "Video call"
    assert html =~ @description
    refute html =~ "Kennenlerngespräch"
    refute html =~ "Videoanruf"
    refute html =~ @description_de
  end

  defp organiser do
    user = insert(:user)

    profile =
      insert(:profile,
        user: user,
        username: "studio",
        booking_theme: "4",
        timezone: @timezone
      )

    schedule =
      insert(:availability_schedule,
        profile: profile,
        is_default: true,
        advance_booking_days: 30,
        min_advance_hours: 0,
        buffer_before_minutes: 0,
        buffer_after_minutes: 0
      )

    insert(:meeting_type,
      user: user,
      name: "Intro call",
      slug: "intro",
      description: @description,
      duration_minutes: 30,
      is_active: true,
      locations: [
        %LocationOption{
          id: UUID.generate(),
          kind: :custom,
          label: "Video call",
          details: "Video call",
          position: 0
        }
      ],
      custom_fields: [
        %FieldDefinition{
          id: UUID.generate(),
          type: "short_text",
          label: @question,
          required: true,
          position: 0
        }
      ]
    )

    for day_of_week <- 1..7 do
      insert(:weekly_availability,
        schedule: schedule,
        day_of_week: day_of_week,
        is_available: true,
        start_time: ~T[09:00:00],
        end_time: ~T[17:00:00]
      )
    end

    profile
  end
end
