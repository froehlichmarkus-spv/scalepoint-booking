defmodule TymeslotWeb.Live.Scheduling.SalesRoomGatingTest do
  use TymeslotWeb.LiveCase, async: false

  @moduletag :scheduling

  import Mox
  import Tymeslot.BookingTestHelpers
  import Tymeslot.ConfigTestHelpers

  alias Tymeslot.Plans
  alias Tymeslot.Plans.SubscriptionManager
  alias Tymeslot.SalesRooms
  alias Tymeslot.SalesRooms.Blocks
  alias Tymeslot.SalesRooms.SalesRoomQueries
  alias Tymeslot.SalesRooms.SalesRoomSchema
  alias Tymeslot.TestMocks
  alias TymeslotWeb.Branding.PoweredBy

  setup :verify_on_exit!

  setup tags do
    Mox.set_mox_from_context(tags)
    TestMocks.setup_calendar_mocks()

    with_config(:tymeslot,
      plans_enabled: true,
      show_branding: true,
      subscription_manager: SubscriptionManager,
      theme_extensions: [{PoweredBy, :badge}]
    )

    :ok
  end

  test "pro shows the story and free keeps the calendar and the badge", %{conn: conn} do
    pro = published_page("prostory", :pro)
    free = published_page("freestory", :free)

    {:ok, pro_view, _html} = live(conn, "/prostory")
    assert has_element?(pro_view, "#sales-room")
    assert has_element?(pro_view, "#sales-room", "Book a conversation")
    assert has_element?(pro_view, "#sales-room-book")
    refute has_element?(pro_view, "[data-testid='powered-by-bookdesk24']")

    {:ok, free_view, _html} = live(conn, "/freestory")
    refute has_element?(free_view, "#sales-room")
    assert has_element?(free_view, "[data-testid='powered-by-bookdesk24']")
    assert render(free_view) =~ "Quick Chat"

    assert SalesRooms.public_for(free.profile, free.user.id) == nil

    assert SalesRooms.public_for(pro.profile, pro.user.id).blocks
           |> hd()
           |> Map.fetch!("headline") ==
             "Book a conversation"
  end

  defp published_page(username, plan) do
    %{user: user, profile: profile} = seed_booking_account("1", username, "Europe/Berlin")

    if plan == :pro do
      assert {:ok, _entitlement} =
               Plans.upsert_entitlement(%{
                 user_id: user.id,
                 plan: "pro",
                 status: "active",
                 source_version: 1
               })

      Plans.invalidate(user.id)
    end

    {:ok, blocks} =
      Blocks.put_text(Blocks.defaults(), "hero", %{
        "headline" => "Book a conversation",
        "subline" => "Pick a time."
      })

    blocks = Blocks.toggle(blocks, "hero")

    {:ok, _room} =
      %SalesRoomSchema{}
      |> SalesRoomSchema.changeset(%{profile_id: profile.id, blocks: blocks})
      |> SalesRoomQueries.insert()

    %{user: user, profile: profile}
  end
end
