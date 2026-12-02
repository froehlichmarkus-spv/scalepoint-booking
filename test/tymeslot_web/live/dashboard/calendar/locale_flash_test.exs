defmodule TymeslotWeb.Dashboard.Calendar.LocaleFlashTest do
  @moduledoc """
  A calendar warning toast follows the saved language and is only that language.

  The German catalogue used to store the English sentence glued to the
  translation, so the toast read as both.
  """

  use TymeslotWeb.LiveCase, async: true

  @moduletag :calendar
  @moduletag :live

  import Mox
  import Phoenix.LiveViewTest
  import Tymeslot.Factory, only: [insert: 2]
  import TymeslotWeb.CalendarSurfaceHelpers

  alias Tymeslot.Integrations.Calendar.CreatedEvent

  @task_timeout 5_000

  setup :verify_on_exit!

  for {locale, present, absent} <- [
        {"en", "Another event is moving. Try again in a moment.",
         "Ein anderes Ereignis wird gerade verschoben"},
        {"de", "Ein anderes Ereignis wird gerade verschoben. Versuche es gleich noch einmal.",
         "Another event is moving"}
      ] do
    test "#{locale} second-move warning is only that language", %{conn: conn} do
      context = owner(conn, locale: unquote(locale))
      review = event(context.integration, "work", "Design review", ~U[2026-10-14 09:00:00Z])
      other = other_account(context.user)
      hold_creates()

      {:ok, lv, _html} = live(context.conn, ~p"/dashboard/calendar")
      open_panel(lv, "event-#{review.id}")
      choose_calendar(lv, "#{other.id}:other")
      assert_receive {:provider_call, task_pid, {:create, _payload}}, @task_timeout
      on_exit(fn -> send(task_pid, :release) end)

      lunch = event(context.integration, "work", "Lunch", ~U[2026-10-14 12:00:00Z])
      open_panel(lv, "event-#{lunch.id}")
      choose_calendar(lv, "#{context.integration.id}:family")
      _synced = :sys.get_state(lv.pid)
      html = render(lv)

      assert html =~ unquote(present)
      refute html =~ unquote(absent)
    end
  end

  defp open_panel(lv, id),
    do: lv |> element("#calendar-canvas") |> render_hook("calendar:edit", %{"id" => id})

  defp choose_calendar(lv, key),
    do: lv |> form("#calendar-panel-calendar-form") |> render_change(%{"calendar" => key})

  defp hold_creates do
    test_pid = self()

    stub(Tymeslot.CalendarMock, :create_event, fn payload, _context ->
      send(test_pid, {:provider_call, self(), {:create, payload}})

      receive do
        :release -> {:ok, CreatedEvent.new(payload.uid)}
      end
    end)
  end

  defp other_account(user) do
    insert(:calendar_integration,
      user: user,
      name: "Other account",
      provider: "google",
      is_active: true,
      calendar_list: [%{"id" => "other", "name" => "Other", "selected" => true}]
    )
  end
end
