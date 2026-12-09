# Local demo for the sales room. No invented customers, logos or testimonials.
# Pictures are generated diagrams, not photographs of people.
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
      %{email: "story@example.com", username: "story", name: "Northline Studio", plan: :pro},
      %{
        email: "calendar@example.com",
        username: "calendar",
        name: "Northline Studio",
        plan: :free
      }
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

      {:ok, profile} =
        ProfileQueries.update_intro(profile, %{
          headline: "A working session for the next quarter.",
          bio:
            "I help a leadership team decide the offer and the plan, then put the first working session on the calendar."
        })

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
    types = MeetingTypeQueries.list_all_meeting_types(user.id)

    case types do
      [] ->
        {:ok, _type} =
          MeetingTypes.create_meeting_type(%{
            user_id: user.id,
            name: "Working session",
            description: "The first working session of the quarter.",
            duration_minutes: 45,
            is_active: true,
            locations: [
              %{
                "kind" => "video",
                "label" => "Video call",
                "details" => "A working session",
                "position" => 0
              }
            ]
          })

      types ->
        keeper = Enum.find(types, &(&1.name == "Working session")) || hd(types)

        keeper
        |> Ecto.Changeset.change(%{
          name: "Working session",
          description: "The first working session of the quarter.",
          duration_minutes: 45,
          is_active: true
        })
        |> Ecto.Changeset.put_embed(:locations, [
          %{kind: "video", label: "Video call", details: "A working session", position: 0}
        ])
        |> Repo.update!()

        Enum.each(List.delete(types, keeper), fn extra ->
          extra |> Ecto.Changeset.change(%{is_active: false}) |> Repo.update!()
        end)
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

  defp ensure_room(profile, pictures) do
    {:ok, blocks} =
      Blocks.put_text(Blocks.defaults(), "hero", %{
        "headline" => "A quarter you can actually run.",
        "subline" =>
          "I sit with a leadership team, decide the offer and the 90-day plan, and leave with the first working session already booked."
      })

    {:ok, blocks} =
      Blocks.put_text(blocks, "offer", %{
        "points" =>
          "The offer, on one page\nA 90-day plan with an owner for each move\nThe weekly meeting that keeps the plan honest"
      })

    {:ok, blocks} =
      Blocks.put_text(blocks, "faq", %{
        "items" => %{
          "0" => %{
            "question" => "Who is the working session for?",
            "answer" =>
              "A founder or a small leadership team that needs the next quarter decided, not another deck."
          },
          "1" => %{
            "question" => "What do we leave with?",
            "answer" => "The offer, the plan, and the dates already on the calendar."
          },
          "2" => %{
            "question" => "What should I bring?",
            "answer" => "The current offer and last quarter's numbers. Nothing else."
          }
        }
      })

    {:ok, blocks} = Blocks.put_text(blocks, "cta", %{"label" => "Book a working session"})

    blocks =
      blocks
      |> Blocks.toggle("hero")
      |> Blocks.toggle("offer")
      |> Blocks.toggle("faq")
      |> Blocks.toggle("cta")
      |> Blocks.toggle("gallery")

    {:ok, blocks} =
      Blocks.set_hero_image(
        blocks,
        store!(profile, pictures.hero),
        "A person at a sunlit desk before a call. Generated illustration, not a customer."
      )

    blocks =
      Enum.reduce(pictures.gallery, blocks, fn {file, caption}, acc ->
        {:ok, acc} = Blocks.add_image(acc, "gallery", store!(profile, file), caption)
        acc
      end)

    {:ok, _room} = SalesRooms.save(profile, blocks)
  end

  defp store!(profile, file) do
    # Storing strips the file in place, so each upload gets its own copy.
    copy =
      Path.join(
        System.tmp_dir!(),
        "sales-room-#{profile.id}-#{System.unique_integer([:positive])}#{Path.extname(file)}"
      )

    File.cp!(file, copy)
    {:ok, path} = Storage.store_image(profile.id, copy)
    path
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
    dir = Path.join(System.tmp_dir!(), "sales-room-pictures")
    script = Path.expand("sales_room_pictures.py", __DIR__)
    {output, 0} = System.cmd("python3", [script, dir])
    if output != "", do: IO.puts(output)

    %{
      hero: Path.expand("../static/images/marketing/booking-hero.jpg", __DIR__),
      gallery: [
        {Path.join(dir, "quarter.png"), "A quarter mapped as four moves"},
        {Path.join(dir, "offer.png"), "The offer, reduced to one page"},
        {Path.join(dir, "week.png"), "How a week is split across the work"}
      ]
    }
  end
end

SeedSalesRoom.run()
