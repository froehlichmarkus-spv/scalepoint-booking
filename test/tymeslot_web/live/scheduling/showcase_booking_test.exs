defmodule TymeslotWeb.Live.Scheduling.ShowcaseBookingTest do
  @moduledoc """
  The showcase page is a public demo: a visitor books on it from the first
  step to the confirmation without a calendar behind it, and nothing real
  happens. No meeting is stored, no job is queued, no mail is sent, and no
  calendar is read or written. The page tells the visitor so.

  A page that is not the showcase, on the same instance, still refuses a guest
  until its host has connected a calendar.
  """

  use TymeslotWeb.LiveCase, async: false

  @moduletag :integration
  @moduletag :bookings

  import Mox
  import Swoosh.TestAssertions
  import Tymeslot.Factory

  alias Oban.Job
  alias Tymeslot.Infrastructure.AvailabilityCache
  alias Tymeslot.Meetings.MeetingSchema
  alias Tymeslot.Repo
  alias Tymeslot.Security.RateLimiter
  alias Tymeslot.Test.ShowcaseBrand
  alias Tymeslot.TestMocks
  alias TymeslotWeb.BookingDriver

  @timezone "Europe/Berlin"

  setup :verify_on_exit!

  setup tags do
    Mox.set_mox_from_context(tags)
    RateLimiter.clear_all()
    AvailabilityCache.clear_all()
    TestMocks.setup_subscription_mocks()
    # The live showcase brand is named ScalePoint Booking. A different name would be
    # written over that word in the confirmation, the way every other string is.
    ShowcaseBrand.install(name: "ScalePoint Booking")

    recaptcha = Application.get_env(:tymeslot, :recaptcha, [])
    Application.put_env(:tymeslot, :recaptcha, Keyword.put(recaptcha, :booking_enabled, false))
    email_service = Application.get_env(:tymeslot, :email_service_module)
    Application.put_env(:tymeslot, :email_service_module, Tymeslot.Emails.EmailService)
    Application.put_env(:swoosh, :shared_test_process, self())

    on_exit(fn ->
      Application.put_env(:tymeslot, :recaptcha, recaptcha)
      Application.put_env(:tymeslot, :email_service_module, email_service)
      Application.delete_env(:swoosh, :shared_test_process)
    end)

    test_pid = self()

    Tymeslot.CalendarMock
    |> stub(:get_events_for_range_fresh, fn _user_id, _start, _end ->
      send(test_pid, :calendar_read)
      {:error, :no_calendar}
    end)
    |> stub(:create_event, fn _event, _context ->
      send(test_pid, :calendar_write)
      {:error, :no_calendar}
    end)

    :ok
  end

  defp organiser(username) do
    user = insert(:user)
    profile = insert(:profile, user: user, username: username, timezone: @timezone)

    schedule =
      insert(:availability_schedule,
        profile: profile,
        is_default: true,
        advance_booking_days: 30,
        min_advance_hours: 0,
        buffer_before_minutes: 0,
        buffer_after_minutes: 0
      )

    insert(:meeting_type, user: user, duration_minutes: 30, name: "Quick Chat", is_active: true)

    for day_of_week <- 1..7 do
      insert(:weekly_availability,
        schedule: schedule,
        day_of_week: day_of_week,
        is_available: true,
        start_time: ~T[09:00:00],
        end_time: ~T[17:00:00]
      )
    end

    %{user: user, profile: profile}
  end

  test "a visitor books the showcase page with no calendar and nothing real happens", %{
    conn: conn
  } do
    %{profile: profile} = organiser(ShowcaseBrand.username())
    jobs_before = Repo.aggregate(Job, :count)

    {:ok, view, html} = live(conn, "/#{profile.username}?timezone=#{@timezone}")
    refute html =~ "hasn’t connected a calendar"

    BookingDriver.book(view)
    _drained = :sys.get_state(view.pid)

    html = render(view)
    refute html =~ "you would receive a confirmation email"
    refute html =~ "Video call (Video call)"
    assert html =~ "This was a demo booking. Nothing was sent."

    assert html =~
             "With your own ScalePoint Booking page, your guest gets a confirmation email here."

    assert html =~ "Create your booking page"
    assert html =~ ~s(href="/auth/signup")
    refute html =~ "Sent to"
    refute html =~ "Confirmation sent to"
    refute html =~ "Check your email"
    refute html =~ "Check your confirmation email"
    refute html =~ "move or cancel the appointment from the confirmation email"
    assert Repo.aggregate(MeetingSchema, :count) == 0
    assert Repo.aggregate(Job, :count) == jobs_before
    assert_no_email_sent()
    refute_received :calendar_read
    refute_received :calendar_write
  end

  test "a page that is not the showcase still asks its host for a calendar", %{conn: conn} do
    %{profile: profile} = organiser("ordinary-host")

    {:ok, _view, html} = live(conn, "/#{profile.username}?timezone=#{@timezone}")

    assert html =~ "hasn’t connected a calendar"
  end
end
