defmodule TymeslotWeb.MarketingController do
  @moduledoc """
  The public ScalePoint Booking page: the v2.8 imagery recipe (hero, mood, one dark
  band, photo CTA). It is not the signed-in product.
  """
  use TymeslotWeb, :controller

  alias Tymeslot.Demo.Showcase

  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, _params) do
    conn
    |> put_layout(false)
    |> put_root_layout(false)
    # `/` is served by RootRedirectController, which reuses this action for
    # unauthenticated visitors. Pin the view so that reuse still renders the
    # public ScalePoint Booking page rather than looking up RootRedirectHTML.
    |> put_view(html: TymeslotWeb.MarketingHTML)
    |> render(:show, demo_path: Showcase.path())
  end
end
