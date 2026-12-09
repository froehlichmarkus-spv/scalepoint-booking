defmodule Tymeslot.Demo.Showcase do
  @moduledoc """
  The public demo booking page.

  A tenant brand document may carry `"showcase": true`. The profile whose
  username that brand names (`/studio` on the live instance) then behaves as a
  demonstration that needs no external calendar:

    * it counts as ready for guests without a connected calendar
      (`Tymeslot.Scheduling.LinkAccessPolicy.check_public_readiness/1`);
    * its free times come from its weekly hours and meeting types alone,
      because the host's calendar is never read
      (`Tymeslot.Availability.Offer.HostCalendar`);
    * a booking made on it goes to `Tymeslot.Bookings.DemoOrchestrator`, which
      stores no meeting, sends no email, writes no calendar event and opens no
      video room. The page says so in a notice after the booking.

  Nothing else changes: the page, the theme, the engine and the rules for
  hours, buffers and notice are the real ones. Every other profile goes to
  `Tymeslot.Demo.NoOp`, which keeps core behaviour.

  This is the configured demo provider (`config :tymeslot, :demo_provider`).
  """
  @behaviour Tymeslot.Demo.Behaviour

  alias Tymeslot.Availability.Offer
  alias Tymeslot.Bookings.DemoOrchestrator
  alias Tymeslot.Brands
  alias Tymeslot.Demo.NoOp

  @doc """
  Whether `profile` is the showcase profile: its username is the one of an
  enabled brand marked `showcase`.
  """
  @spec profile?(term()) :: boolean()
  def profile?(%{username: username}) when is_binary(username) and username != "" do
    match?(%{showcase: true}, Brands.for_username(username))
  end

  def profile?(_profile), do: false

  @doc """
  The public path of the showcase page, or `nil` when no enabled brand is
  marked `showcase`, so a link to it is shown only where the page exists.
  """
  @spec path() :: String.t() | nil
  def path do
    case Enum.find(Brands.all(), &(&1.showcase == true and present?(&1.username))) do
      nil -> nil
      brand -> "/" <> brand.username
    end
  end

  defp present?(value), do: is_binary(value) and value != ""

  # A page's context is its socket, or the plain map a caller builds from the
  # socket's assigns.
  @impl Tymeslot.Demo.Behaviour
  def demo_mode?(%{assigns: assigns}) when is_map(assigns),
    do: profile?(Map.get(assigns, :organizer_profile))

  def demo_mode?(%{organizer_profile: profile}), do: profile?(profile)
  def demo_mode?(_context), do: false

  @impl Tymeslot.Demo.Behaviour
  def get_orchestrator(context) do
    if demo_mode?(context), do: DemoOrchestrator, else: NoOp.get_orchestrator(context)
  end

  # `Offer` hands a demo request to the provider. The showcase answers it from
  # the real engine, asked as an ordinary request: the host's weekly hours,
  # buffers and notice decide, and no calendar is read.
  @impl Tymeslot.Demo.Behaviour
  def get_available_slots(
        date_string,
        duration,
        user_timezone,
        _organizer_user_id,
        organizer_profile,
        context
      ) do
    organizer_profile
    |> engine_request(user_timezone, context)
    |> Offer.slots_for_date(date_string, duration)
  end

  @impl Tymeslot.Demo.Behaviour
  def get_range_availability(
        _user_id,
        start_date,
        end_date,
        user_timezone,
        organizer_profile,
        context,
        duration_minutes
      ) do
    organizer_profile
    |> engine_request(user_timezone, context)
    |> Offer.days_in_range(start_date, end_date, duration_minutes)
  end

  defp engine_request(profile, user_timezone, context) do
    %{
      profile: profile,
      user_timezone: user_timezone,
      meeting_type: context && Map.get(context, :meeting_type),
      demo_mode?: false
    }
  end

  for {name, arity} <- Tymeslot.Demo.Behaviour.behaviour_info(:callbacks),
      {name, arity} not in [
        {:demo_mode?, 1},
        {:get_orchestrator, 1},
        {:get_available_slots, 6},
        {:get_range_availability, 7}
      ] do
    args = Macro.generate_arguments(arity, __MODULE__)

    @impl Tymeslot.Demo.Behaviour
    def unquote(name)(unquote_splicing(args)), do: NoOp.unquote(name)(unquote_splicing(args))
  end
end
