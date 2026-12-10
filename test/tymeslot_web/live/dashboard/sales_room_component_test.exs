defmodule TymeslotWeb.Dashboard.SalesRoomComponentTest do
  use TymeslotWeb.LiveCase, async: false

  @moduletag :dashboard

  import Tymeslot.ConfigTestHelpers
  import Tymeslot.DashboardTestHelpers

  alias Tymeslot.Plans
  alias Tymeslot.SalesRooms
  alias Tymeslot.SalesRooms.Blocks

  setup %{conn: conn} do
    with_config(:tymeslot, plans_enabled: true)
    setup_dashboard_user(%{conn: conn})
  end

  test "a free host sees the blocks and cannot publish them", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/dashboard/sales-room")

    assert html =~ "These blocks stay on your account. Pro publishes them beside the calendar."
    assert has_element?(view, "#sales-room-upgrade")
    assert has_element?(view, "#sales-room-form-hero button[disabled]")
    assert has_element?(view, "h1", "Sales room")
  end

  test "a pro host reorders the blocks and saves the hero", %{
    conn: conn,
    user: user,
    profile: profile
  } do
    grant_pro(user)

    {:ok, view, _html} = live(conn, ~p"/dashboard/sales-room")

    refute has_element?(view, "#sales-room-upgrade")

    view
    |> element("#sales-room-down-hero")
    |> render_click()

    {:ok, room} = SalesRooms.ensure(profile)
    assert Enum.take(Enum.map(Blocks.normalize(room.blocks), & &1["id"]), 2) == ["offer", "hero"]

    view
    |> form("#sales-room-form-hero", %{
      "block" => %{"headline" => "Book a conversation", "subline" => "Pick a time."}
    })
    |> render_submit()

    {:ok, saved} = SalesRooms.ensure(profile)
    hero = Enum.find(saved.blocks, &(&1["id"] == "hero"))
    assert hero["headline"] == "Book a conversation"
    assert hero["subline"] == "Pick a time."
  end

  defp grant_pro(user) do
    assert {:ok, _entitlement} =
             Plans.upsert_entitlement(%{
               user_id: user.id,
               plan: "pro",
               status: "active",
               source_version: 1
             })

    Plans.invalidate(user.id)
  end
end
