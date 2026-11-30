defmodule TymeslotWeb.Dashboard.PlanComponent do
  @moduledoc """
  Plan & billing page. Prices are the configured display prices, not a live
  Stripe read. Checkout and the customer portal are URLs from growth-os-billing.

  The buttons are ordinary form posts. A dropped LiveView socket still submits
  them, and the controller creates the session and redirects.
  """

  use TymeslotWeb, :live_component
  use Gettext, backend: TymeslotWeb.Gettext

  alias Tymeslot.Plans

  @impl Phoenix.LiveComponent
  def update(assigns, socket) do
    socket = assign(socket, assigns)

    socket =
      if connected?(socket) and checkout_success?(assigns) and
           socket.assigns[:resync_armed] != true do
        Process.send_after(self(), {:plan_resync, assigns.id}, 10_000)
        assign(socket, :resync_armed, true)
      else
        socket
      end

    {:ok, load(socket)}
  end

  @impl Phoenix.LiveComponent
  def render(assigns) do
    ~H"""
    <div id={@id}>
      <.dashboard_page icon="hero-credit-card" title={dgettext("plans", "Plan & billing")}>
        <div class="gos-plan">
          <section class="gos-plan-card">
            <p
              id="plan-state"
              data-plan-state={state_name(@billing_state)}
              data-testid={state_testid(@billing_state)}
              class={state_class(@billing_state)}
              role={state_role(@billing_state)}
            >
              {plan_line(@billing_state)}
            </p>
            <p
              :if={@payment_failed and not match?({:past_due, _date}, @billing_state)}
              class="gos-alert"
              role="alert"
              data-testid="payment-failed"
            >
              {dgettext("plans", "Payment failed. Update your payment method.")}
            </p>
            <p :if={@checkout_success} class="gos-plan-muted" data-testid="checkout-pending">
              {dgettext("plans", "Activating your plan…")}
            </p>
            <p class="gos-plan-muted">
              {dgettext("plans", "Event types")}: {usage(@usage, :meeting_types, @limits)} · {dgettext(
                "plans",
                "Calendars"
              )}: {usage(@usage, :calendar_integrations, @limits)}
            </p>
            <div id="plan-actions" class="gos-plan-actions">
              <.billing_form
                :if={@billing_state == :paused}
                id="plan-portal"
                action={~p"/dashboard/plan/portal"}
              >
                <.portal_button state={@billing_state} />
              </.billing_form>
              <.billing_form id="plan-checkout-month-form" action={~p"/dashboard/plan/checkout"}>
                <button
                  id="plan-checkout-month"
                  type="submit"
                  name="interval"
                  value="month"
                  class="action-button action-button--primary"
                  data-testid="checkout-month"
                >
                  {dgettext("plans", "Pro monthly – %{price}", price: @prices.monthly.amount)}
                  <span data-testid="price-tax">{dgettext("plans", "net, plus VAT")}</span>
                </button>
              </.billing_form>
              <.billing_form id="plan-checkout-year-form" action={~p"/dashboard/plan/checkout"}>
                <button
                  id="plan-checkout-year"
                  type="submit"
                  name="interval"
                  value="year"
                  class="action-button action-button--primary"
                  data-testid="checkout-year"
                >
                  {dgettext("plans", "Pro yearly – %{price}", price: @prices.yearly.amount)}
                  <span data-testid="price-tax">{dgettext("plans", "net, plus VAT")}</span>
                  <span :if={@prices.yearly[:note]}>({price_note(@prices.yearly.note)})</span>
                </button>
              </.billing_form>
              <.billing_form
                :if={@billing_state != :paused}
                id="plan-portal"
                action={~p"/dashboard/plan/portal"}
              >
                <.portal_button state={@billing_state} />
              </.billing_form>
            </div>
          </section>
          <section class="gos-plan-card">
            <table class="gos-plan-table">
              <thead>
                <tr>
                  <th>{dgettext("plans", "Feature")}</th>
                  <th>Free</th>
                  <th>Pro</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={{label, free, pro} <- @rows}>
                  <td>{label}</td>
                  <td>{free}</td>
                  <td>{pro}</td>
                </tr>
              </tbody>
            </table>
            <p class="gos-plan-muted mt-3">
              {dgettext(
                "plans",
                "Prices are net. VAT IDs for reverse charge are collected by billing."
              )}
            </p>
          </section>
        </div>
      </.dashboard_page>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :action, :string, required: true
  slot :inner_block, required: true

  defp billing_form(assigns) do
    ~H"""
    <form id={@id} action={@action} method="post" novalidate>
      <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
      {render_slot(@inner_block)}
    </form>
    """
  end

  attr :state, :any, required: true

  defp portal_button(assigns) do
    ~H"""
    <button
      id="plan-manage-billing"
      type="submit"
      class={portal_class(@state)}
      data-testid={portal_testid(@state)}
    >
      {portal_label(@state)}
    </button>
    """
  end

  defp load(socket) do
    user = socket.assigns.current_user
    plan = Plans.effective_plan(user.id)
    entitlement = Plans.get_entitlement(user.id)

    socket
    |> assign(:plan, plan)
    |> assign(:entitlement, entitlement)
    |> assign(:billing_state, billing_state(plan, entitlement))
    |> assign(:limits, Plans.limits(plan))
    |> assign(:usage, Plans.usage(user.id))
    |> assign(:prices, Plans.display_prices())
    |> assign(:checkout_success, checkout_success?(socket.assigns))
    |> assign(:payment_failed, payment_failed?(socket.assigns))
    |> assign(:rows, comparison_rows())
  end

  defp billing_state(_plan, %{status: "trialing", trial_ends_at: %DateTime{} = ends}) do
    if future?(ends), do: {:trialing, ends}, else: :free
  end

  defp billing_state(_plan, %{status: "past_due", grace_until: %DateTime{} = until}) do
    if future?(until), do: {:past_due, until}, else: :paused
  end

  defp billing_state(_plan, %{status: status}) when status in ["past_due", "unpaid"], do: :paused
  defp billing_state(:pro, _entitlement), do: :active
  defp billing_state(_plan, _entitlement), do: :free

  defp future?(%DateTime{} = at), do: DateTime.compare(at, DateTime.utc_now(:second)) == :gt

  defp plan_line({:trialing, %DateTime{} = ends}) do
    dgettext("plans", "Pro trial until %{date}", date: format_date(ends))
  end

  defp plan_line({:past_due, %DateTime{} = until}) do
    dgettext(
      "plans",
      "Payment failed. Update your payment method. Pro stays available until %{date}.",
      date: format_date(until)
    )
  end

  defp plan_line(:paused), do: dgettext("plans", "Pro features are paused.")
  defp plan_line(:active), do: dgettext("plans", "You are on Pro.")
  defp plan_line(:free), do: dgettext("plans", "You are on Free.")

  defp portal_label(:paused), do: dgettext("plans", "Reactivate Pro")
  defp portal_label(_state), do: dgettext("plans", "Manage billing")

  defp portal_class(:paused), do: "action-button action-button--primary"
  defp portal_class(_state), do: "action-button action-button--secondary"

  defp portal_testid(:paused), do: "reactivate-pro"
  defp portal_testid(_state), do: "manage-billing"

  defp state_name({:trialing, _ends}), do: "trialing"
  defp state_name({:past_due, _until}), do: "past_due"
  defp state_name(state), do: Atom.to_string(state)

  defp state_testid({:past_due, _until}), do: "payment-failed"
  defp state_testid(_state), do: "plan-state"

  defp state_class({:past_due, _until}), do: "gos-alert"
  defp state_class(_state), do: "gos-plan-muted"

  defp state_role({:past_due, _until}), do: "alert"
  defp state_role(_state), do: nil

  defp format_date(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d")

  defp price_note("2 months free"), do: dgettext("plans", "2 months free")
  defp price_note(note), do: note

  defp checkout_success?(assigns) do
    params = assigns[:params] || %{}
    param(params, :checkout) == "success"
  end

  defp payment_failed?(assigns) do
    params = assigns[:params] || %{}
    param(params, :billing) == "payment_failed"
  end

  defp usage(usage, key, limits) do
    cap = limits[key]
    cap = if cap == :infinity, do: "∞", else: cap
    "#{usage[key]}/#{cap}"
  end

  defp comparison_rows do
    [
      {dgettext("plans", "Event types"), "1", dgettext("plans", "Unlimited")},
      {dgettext("plans", "Calendars"), "1", dgettext("plans", "Unlimited")},
      {dgettext("plans", "Google Calendar"), dgettext("plans", "One"),
       dgettext("plans", "Unlimited")},
      {dgettext("plans", "Google Meet, Zoom, Teams"), "—", dgettext("plans", "Included")},
      {dgettext("plans", "Group, polls, recurring"), "—", dgettext("plans", "Included")},
      {dgettext("plans", "Payments, webhooks, reminders"), "—", dgettext("plans", "Included")},
      {dgettext("plans", "Powered by BookDesk24"), dgettext("plans", "Always"),
       dgettext("plans", "Hidden")},
      {dgettext("plans", "Your logo and accent"), "—", dgettext("plans", "On your booking page")}
    ]
  end

  defp param(params, key) when is_list(params), do: Keyword.get(params, key)

  defp param(params, key) when is_map(params) do
    case Map.fetch(params, key) do
      {:ok, value} -> value
      :error -> Map.get(params, Atom.to_string(key))
    end
  end

  defp param(_params, _key), do: nil
end
