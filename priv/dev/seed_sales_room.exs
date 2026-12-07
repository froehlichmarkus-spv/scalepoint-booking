# Local demo for the sales room. No invented customers, logos or testimonials.
# The picture is drawn here: flat blocks of the product colours.
#
#   PLANS_ENABLED=true SPV_DEMO_CALENDAR=true mix run priv/dev/seed_sales_room.exs

Mix.Task.run("app.start")

defmodule SeedSalesRoom do
  alias Tymeslot.Auth
  alias Tymeslot.Availability.AvailabilityActions
  alias Tymeslot.Availability.AvailabilityScheduleQueries
  alias Tymeslot.Integrations.Calendar.Management
  alias Tymeslot.MeetingTypes
  alias Tymeslot.MeetingTypes.MeetingTypeQueries
  alias Tymeslot.Profiles.ProfileSchema
  alias Tymeslot.Plans
  alias Tymeslot.Profiles
  alias Tymeslot.Profiles.ProfileQueries
  alias Tymeslot.Repo
  alias Tymeslot.SalesRooms
  alias Tymeslot.SalesRooms.Blocks
  alias Tymeslot.SalesRooms.Storage

  @password "Correct-horse-battery-9"

  def run do
    picture = draw_picture()

    hosts = [
      %{email: "story@example.com", username: "story", name: "Studio", plan: :pro},
      %{email: "calendar@example.com", username: "calendar", name: "Studio", plan: :free}
    ]

    Enum.each(hosts, fn host ->
      user = ensure_user(host)
      profile = Profiles.get_profile(user.id)
      {:ok, profile} = ProfileQueries.update_username(profile, host.username)

      {:ok, profile} =
        profile
        |> Ecto.Changeset.change(%{full_name: host.name, timezone: "Europe/Berlin"})
        |> Repo.update()

      {:ok, profile} = Profiles.update_booking_theme(profile, "4")
      # Saving the room is a Pro action. Both accounts are Pro while the
      # content is written; the free host is then downgraded and the blocks stay.
      set_plan(user, :pro)
      ensure_hours(profile)
      ensure_meeting(user)
      ensure_calendar(user, host.email)
      ensure_room(profile, picture)
      set_plan(user, host.plan)
      IO.puts("ready /#{host.username} (#{host.plan}) #{host.email}")
    end)
  end

  defp ensure_user(host) do
    case Repo.get_by(Tymeslot.Auth.UserSchema, email: host.email) do
      %Tymeslot.Auth.UserSchema{} = user ->
        user

      nil ->
        {:ok, user, _message} =
          Auth.register_user(
            %{"email" => host.email, "password" => @password},
            via: :provisioning,
            ip: {127, 0, 0, 1}
          )

        now = DateTime.utc_now(:second)

        user
        |> Ecto.Changeset.change(%{
          verified_at: now,
          onboarding_completed_at: now,
          name: host.name
        })
        |> Repo.update!()
    end
  end

  defp ensure_hours(profile) do
    schedule = AvailabilityScheduleQueries.get_default(profile.id)

    Enum.each(1..7, fn day ->
      AvailabilityActions.update_day_hours(profile.id, schedule.id, day, "09:00", "17:00")
    end)
  end

  defp ensure_meeting(user) do
    existing = MeetingTypeQueries.list_all_meeting_types(user.id)

    unless Enum.any?(existing, &(&1.name == "Conversation")) do
      {:ok, _type} =
        MeetingTypes.create_meeting_type(%{
          user_id: user.id,
          name: "Conversation",
          duration_minutes: 30,
          is_active: true,
          locations: [
            %{"kind" => "custom", "label" => "Online", "details" => "A call", "position" => 0}
          ]
        })
    end
  end

  defp ensure_calendar(user, email) do
    Management.insert_integration(%{
      user_id: user.id,
      name: "Demo calendar",
      provider: "demo",
      is_active: true,
      base_url: "https://demo.localhost",
      provider_account_email: email
    })
  end

  defp ensure_room(profile, picture) do
    {:ok, blocks} =
      Blocks.put_text(Blocks.defaults(), "hero", %{
        "headline" => "Book a conversation",
        "subline" => "Pick a time. The story on this page is yours to write."
      })

    {:ok, blocks} =
      Blocks.put_text(blocks, "offer", %{
        "points" =>
          "A clear offer beside the calendar\nYour photos, a video, and a brochure\nQuestions answered before you meet"
      })

    {:ok, blocks} =
      Blocks.put_text(blocks, "faq", %{
        "items" => %{
          "0" => %{
            "question" => "How do I book?",
            "answer" => "Choose a free time on the calendar. You get a confirmation straight away."
          },
          "1" => %{
            "question" => "Can I move the meeting?",
            "answer" => "The confirmation has a link to pick another time."
          }
        }
      })

    {:ok, blocks} = Blocks.put_text(blocks, "cta", %{"label" => "Choose a time"})

    blocks =
      blocks
      |> Blocks.toggle("hero")
      |> Blocks.toggle("offer")
      |> Blocks.toggle("faq")
      |> Blocks.toggle("cta")

    {:ok, room} = SalesRooms.save(profile, blocks)

    case Storage.store_image(profile.id, picture) do
      {:ok, path} ->
        {:ok, with_image} = Blocks.add_image(room.blocks, "gallery", path, "Geometric colour field")
        with_image = Blocks.toggle(with_image, "gallery")
        {:ok, _saved} = SalesRooms.save(profile, with_image)

      {:error, reason} ->
        IO.puts("picture skipped: #{inspect(reason)}")
    end
  end

  defp set_plan(user, :pro) do
    {:ok, _entitlement} =
      Plans.upsert_entitlement(%{
        user_id: user.id,
        plan: "pro",
        status: "active",
        source_version: System.system_time(:second)
      })

    Plans.invalidate(user.id)
  end

  defp set_plan(user, :free) do
    {:ok, _entitlement} =
      Plans.upsert_entitlement(%{
        user_id: user.id,
        plan: "free",
        status: "canceled",
        source_version: System.system_time(:second)
      })

    Plans.invalidate(user.id)
  end

  defp draw_picture do
    path = Path.join(System.tmp_dir!(), "sales-room-field.png")
    script = Path.join(System.tmp_dir!(), "sales-room-field.py")

    File.write!(script, """
    import struct, sys, zlib
    w, h = 960, 540
    navy, teal, sand = (17, 30, 50), (70, 145, 137), (246, 245, 242)
    rows = []
    for y in range(h):
        row = bytearray([0])
        for x in range(w):
            if 80 <= x <= 420 and 70 <= y <= 470:
                colour = teal
            elif 480 <= x <= 880 and 140 <= y <= 400:
                colour = navy
            else:
                colour = sand
            row.extend(colour)
        rows.append(bytes(row))
    raw = b"".join(rows)
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    png = b"\\x89PNG\\r\\n\\x1a\\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    open(sys.argv[1], "wb").write(png)
    """)

    {output, 0} = System.cmd("python3", [script, path])
    if output != "", do: IO.puts(output)
    path
  end
end

SeedSalesRoom.run()
