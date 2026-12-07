defmodule Tymeslot.SalesRoomsTest do
  use Tymeslot.DataCase, async: false

  @moduletag :scheduling

  import Tymeslot.ConfigTestHelpers
  import Tymeslot.Factory

  alias Tymeslot.Plans
  alias Tymeslot.SalesRooms
  alias Tymeslot.SalesRooms.Blocks
  alias Tymeslot.SalesRooms.Embeds
  alias Tymeslot.SalesRooms.Storage

  setup do
    with_config(:tymeslot, plans_enabled: true)
    user = insert(:user)
    profile = insert(:profile, user: user)
    %{user: user, profile: profile}
  end

  test "a hero picture survives a later edit" do
    path = "sales_rooms/1/images/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee.png"
    {:ok, blocks} = Blocks.set_hero_image(Blocks.defaults(), path, "Abstract field")
    {:ok, blocks} = Blocks.put_text(blocks, "hero", %{"headline" => "A quarter you can run"})

    hero = Enum.find(blocks, &(&1["type"] == "hero"))
    assert hero["image"]["alt"] == "Abstract field"
    assert hero["headline"] == "A quarter you can run"
  end

  test "a youtube, vimeo or loom link becomes a fixed embed address" do
    assert {:ok, %{src: "https://www.youtube-nocookie.com/embed/dQw4w9wgxcQ"}} =
             Embeds.parse("https://www.youtube.com/watch?v=dQw4w9wgxcQ")

    assert {:ok, %{src: "https://player.vimeo.com/video/123456789"}} =
             Embeds.parse("https://vimeo.com/123456789")

    assert {:ok, %{src: "https://www.loom.com/embed/0123456789abcdef0123456789abcdef"}} =
             Embeds.parse("https://www.loom.com/share/0123456789abcdef0123456789abcdef")

    assert :error = Embeds.parse("https://example.com/watch?v=dQw4w9wgxcQ")
    assert :error = Embeds.parse("javascript:alert(1)")
  end

  test "a brochure with an action is refused and a plain pdf is stored", %{profile: profile} do
    assert {:error, :unsafe_pdf} =
             Storage.store_pdf(profile.id, write_pdf!("%PDF-1.4\n/JavaScript (alert)"))

    {:ok, path} = Storage.store_pdf(profile.id, write_pdf!("%PDF-1.4\n1 0 obj<<>>endobj\n%%EOF"))
    assert String.ends_with?(path, ".pdf")
  end

  test "free cannot publish, and a downgrade keeps the blocks", %{user: user, profile: profile} do
    refute SalesRooms.allowed?(user.id)

    {:ok, room} = SalesRooms.ensure(profile)
    {:ok, blocks} = Blocks.put_text(room.blocks, "hero", %{"headline" => "Book a conversation"})
    blocks = Blocks.toggle(blocks, "hero")

    assert {:error, :pro_required} = SalesRooms.save(profile, blocks)
    assert SalesRooms.public_for(profile, user.id) == nil

    grant_pro(user)
    assert SalesRooms.allowed?(user.id)
    assert {:ok, _saved} = SalesRooms.save(profile, blocks)

    assert [%{"headline" => "Book a conversation"}] =
             SalesRooms.public_for(profile, user.id).blocks

    grant_free(user)
    refute SalesRooms.allowed?(user.id)
    assert SalesRooms.public_for(profile, user.id) == nil

    {:ok, kept} = SalesRooms.ensure(profile)
    assert Enum.any?(kept.blocks, &(&1["headline"] == "Book a conversation"))
  end

  test "moving a block changes the order the editor stores", %{user: user, profile: profile} do
    grant_pro(user)
    {:ok, room} = SalesRooms.ensure(profile)
    moved = Blocks.move(room.blocks, "hero", "down")
    assert {:ok, saved} = SalesRooms.save(profile, moved)
    assert Enum.take(Enum.map(saved.blocks, & &1["id"]), 2) == ["offer", "hero"]
  end

  test "an empty testimonial is not shown" do
    blocks = Blocks.toggle(Blocks.defaults(), "testimonials")

    assert Blocks.presentable(blocks) == []
  end

  defp grant_pro(user) do
    assert {:ok, _entitlement} =
             Plans.upsert_entitlement(%{
               user_id: user.id,
               plan: "pro",
               status: "active",
               source_version: 2
             })

    Plans.invalidate(user.id)
  end

  defp grant_free(user) do
    assert {:ok, _entitlement} =
             Plans.upsert_entitlement(%{
               user_id: user.id,
               plan: "free",
               status: "canceled",
               source_version: 3
             })

    Plans.invalidate(user.id)
  end

  defp write_pdf!(body) do
    path = Path.join(System.tmp_dir!(), "sales-room-#{System.unique_integer([:positive])}.pdf")
    File.write!(path, body)
    path
  end
end
