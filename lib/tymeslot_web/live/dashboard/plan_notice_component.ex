defmodule TymeslotWeb.Dashboard.PlanNoticeComponent do
  @moduledoc """
  Dashboard banner for a trial ending within three days, a past-due plan, or
  more calendars than Free includes. Calendars are not disconnected.
  """

  use TymeslotWeb, :live_component
  use Gettext, backend: TymeslotWeb.Gettext

  alias Tymeslot.Clock
  alias Tymeslot.Plans

  @impl Phoenix.LiveComponent
  def update(assigns, socket) do
    user = assigns.current_user
    {message, manage_billing} = notice(user.id)

    {:ok,
     socket
     |> assign(assigns)
     |> assign(:message, message)
     |> assign(:manage_billing, manage_billing)}
  end

  @impl Phoenix.LiveComponent
  def render(assigns) do
    ~H"""
    <div id={@id}>
      <div :if={@message} class="gos-plan-notice" data-testid="plan-notice">
        <p>{@message}</p>
        <form :if={@manage_billing} action={~p"/dashboard/plan/portal"} method="post" novalidate>
          <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
          <button type="submit" data-testid="plan-notice-manage-billing">
            {dgettext("plans", "Manage billing")}
          </button>
        </form>
      </div>
    </div>
    """
  end

  defp notice(user_id) do
    if Plans.enabled?() do
      entitlement = Plans.get_entitlement(user_id)
      usage = Plans.usage(user_id)
      plan = Plans.effective_plan(user_id)

      cond do
        past_due_open?(entitlement) ->
          {dgettext("plans", "A payment is past due. Update billing to keep Pro."), true}

        entitlement && entitlement.status == "trialing" && ending_soon?(entitlement.trial_ends_at) ->
          {dgettext("plans", "Your Pro trial ends within 3 days."), false}

        plan == :free and usage.calendar_integrations > 1 ->
          {dgettext(
             "plans",
             "You are using %{count} of 1 calendars. Upgrade or remove the extra ones. Existing calendars still block double bookings.",
             count: usage.calendar_integrations
           ), false}

        plan == :free and usage.meeting_types > 1 ->
          {dgettext(
             "plans",
             "Only your oldest bookable event type is public. The others are paused, not deleted."
           ), false}

        true ->
          {nil, false}
      end
    else
      {nil, false}
    end
  end

  defp past_due_open?(%{status: "past_due", grace_until: %DateTime{} = until} = entitlement) do
    DateTime.compare(until, Plans.comparison_now(entitlement)) == :gt
  end

  defp past_due_open?(_entitlement), do: false

  defp ending_soon?(%DateTime{} = ends) do
    DateTime.diff(ends, Clock.utc_now(), :second) in 0..(3 * 24 * 3600)
  end

  defp ending_soon?(_unused21), do: false
end
