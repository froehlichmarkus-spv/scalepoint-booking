defmodule TymeslotWeb.Themes.Shared.Components.DemoConfirmation do
  @moduledoc """
  What a demo booking's confirmation says instead of naming an inbox.

  A showcase page, and any other page the configured demo provider treats
  as a demo (`Tymeslot.Demo.demo_mode?/1`), books through
  `Tymeslot.Bookings.DemoOrchestrator`: nothing is stored and nothing is
  sent. The ordinary confirmation would still say the details went to the
  guest's address and that a later change is in that email. This replaces
  both lines with a short notice and a link to make a real page.

  Neutral class names; the styling is shared by every theme, in
  `assets/css/scheduling/shared/components/demo-confirmation.css`, and reads
  the role tokens each theme defines (`shared/tokens.css`).
  """

  use Phoenix.Component
  use Gettext, backend: TymeslotWeb.Gettext
  use TymeslotWeb, :verified_routes

  alias Tymeslot.Demo

  @doc """
  Whether this confirmation is a demo. `assigns` is the confirmation
  component's own assigns, which carry `organizer_profile`.
  """
  @spec demo?(map()) :: boolean()
  def demo?(assigns) when is_map(assigns), do: Demo.demo_mode?(assigns)

  attr :class, :string, default: nil

  @doc "The notice that nothing was sent, and the link to create a booking page."
  @spec note(map()) :: Phoenix.LiveView.Rendered.t()
  def note(assigns) do
    ~H"""
    <div class={["demo-confirmation", @class]} data-testid="demo-confirmation">
      <p class="demo-confirmation__text">
        {dgettext("booking_confirmation", "This was a demo booking. Nothing was sent.")}
        {dgettext(
          "booking_confirmation",
          "With your own ScalePoint Booking page, your guest gets a confirmation email here."
        )}
      </p>
      <a href={~p"/auth/signup"} class="demo-confirmation__cta" data-testid="demo-signup">
        {dgettext("booking_confirmation", "Create your booking page")}
      </a>
    </div>
    """
  end
end
