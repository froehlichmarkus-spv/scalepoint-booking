defmodule TymeslotWeb.RootRedirectController do
  @moduledoc """
  Handles the root path.

    * Redirects authenticated users to the dashboard.
    * Renders the public ScalePoint Booking marketing landing page for unauthenticated
      visitors, so `/` is a public homepage rather than a login wall.
  """
  use TymeslotWeb, :controller

  alias TymeslotWeb.MarketingController

  @doc "Redirects `/` to the dashboard, or renders the public landing page."
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    if conn.assigns[:current_user] do
      redirect(conn, to: ~p"/dashboard")
    else
      MarketingController.show(conn, params)
    end
  end
end
