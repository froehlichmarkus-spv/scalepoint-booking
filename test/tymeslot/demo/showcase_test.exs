defmodule Tymeslot.Demo.ShowcaseTest do
  @moduledoc """
  The showcase provider: the one profile an enabled brand marks `showcase`
  gets a demo booking page with no calendar, and every other profile keeps the
  core behaviour.
  """

  use Tymeslot.DataCase, async: false

  @moduletag :demo
  @moduletag :availability

  import Mox
  import Tymeslot.AvailabilityTestHelpers

  alias Tymeslot.Availability.Offer
  alias Tymeslot.Bookings.DemoOrchestrator
  alias Tymeslot.Bookings.Orchestrator
  alias Tymeslot.Brands
  alias Tymeslot.CalendarMock
  alias Tymeslot.Clock
  alias Tymeslot.Demo
  alias Tymeslot.Demo.Showcase
  alias Tymeslot.Scheduling.LinkAccessPolicy
  alias Tymeslot.Test.ClockHelpers
  alias Tymeslot.Test.ShowcaseBrand
  alias Tymeslot.TestMocks

  setup :verify_on_exit!

  setup do
    TestMocks.setup_all_mocks()
    ClockHelpers.freeze_clock(DateTime.utc_now(:second))
    :ok
  end

  describe "with a showcase brand" do
    setup do
      ShowcaseBrand.install()
    end

    test "profile?/1 is true only for the brand's username" do
      assert Showcase.profile?(%{username: ShowcaseBrand.username()})
      refute Showcase.profile?(%{username: "someone-else"})
      refute Showcase.profile?(%{username: ""})
      refute Showcase.profile?(%{username: nil})
      refute Showcase.profile?(nil)
    end

    test "the page's footer link goes to the product page, not to a host of its own" do
      brand = Enum.find(Brands.all(), &(&1.showcase == true))
      Brands.bind(brand)

      assert Brands.footer_href() == "/scalepoint-booking"
    end

    test "path/0 names the page" do
      assert Showcase.path() == "/" <> ShowcaseBrand.username()
    end

    test "demo mode and the demo orchestrator follow the page's organiser" do
      showcase = %{assigns: %{organizer_profile: %{username: ShowcaseBrand.username()}}}
      other = %{assigns: %{organizer_profile: %{username: "someone-else"}}}

      assert Demo.demo_mode?(showcase)
      assert Demo.demo_mode?(%{organizer_profile: %{username: ShowcaseBrand.username()}})
      assert Demo.get_orchestrator(showcase) == DemoOrchestrator

      refute Demo.demo_mode?(other)
      refute Demo.demo_mode?(%{assigns: %{}})
      refute Demo.demo_mode?(%{})
      assert Demo.get_orchestrator(other) == Orchestrator
    end

    test "the page is ready for guests without a calendar" do
      %{profile: profile} =
        create_bookable_profile(profile: %{username: ShowcaseBrand.username()})

      assert {:ok, :ready} = LinkAccessPolicy.check_public_readiness(profile)
    end

    test "a profile that is not the showcase still needs a calendar" do
      %{profile: profile} = create_bookable_profile()

      assert {:error, :no_calendar} = LinkAccessPolicy.check_public_readiness(profile)
    end

    test "free times come from the weekly hours and the host's calendar is never read" do
      %{profile: profile} =
        create_bookable_profile(profile: %{username: ShowcaseBrand.username()})

      test_pid = self()

      stub(CalendarMock, :get_events_for_range_fresh, fn _user_id, _start, _end ->
        send(test_pid, :calendar_read)
        {:error, :must_not_be_read}
      end)

      request = %{profile: profile, user_timezone: "Etc/UTC", demo_mode?: true}
      from = Date.add(Clock.utc_today(), 2)
      to = Date.add(from, 13)

      assert {:ok, days} = Offer.days_in_range(request, from, to, 30)
      assert Enum.any?(days, fn {_date, free?} -> free? end)

      open_day =
        Enum.find(Date.range(from, to), fn date ->
          Date.day_of_week(date) in 1..5 and days[Date.to_iso8601(date)]
        end)

      assert {:ok, slots} = Offer.slots_for_date(request, Date.to_iso8601(open_day), 30)
      assert slots != []

      weekend =
        Enum.find(Date.range(from, to), fn date -> Date.day_of_week(date) in [6, 7] end)

      assert {:ok, []} = Offer.slots_for_date(request, Date.to_iso8601(weekend), 30)
      refute days[Date.to_iso8601(weekend)]

      refute_received :calendar_read
    end
  end

  describe "without a showcase brand" do
    test "no profile is a showcase and no page is linked" do
      refute Showcase.profile?(%{username: "markus"})
      refute Showcase.profile?(%{username: ShowcaseBrand.username()})
      assert Showcase.path() == nil
    end

    test "a brand with showcase switched off does not make one" do
      ShowcaseBrand.install(showcase: false)

      refute Showcase.profile?(%{username: ShowcaseBrand.username()})
      assert Showcase.path() == nil
    end

    test "every other callback is the core behaviour" do
      refute Demo.demo_mode?(%{})
      refute Demo.demo_profile?(%{username: "markus"})
      refute Demo.demo_username?("markus")
      assert Demo.booking_window_days(nil) == 90
      assert Demo.get_orchestrator(%{}) == Orchestrator
    end
  end
end
