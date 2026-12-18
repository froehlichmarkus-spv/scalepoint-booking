defmodule TymeslotWeb.Brands.SalesRoomTest do
  @moduledoc """
  The brand panel on a booking page. The hero line is a heading: the
  masthead's name is the `h1` above it, so this stays an `h2`.
  """
  use TymeslotWeb.ConnCase, async: true

  @moduletag :themes
  @moduletag :components
  @moduletag :unit

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias TymeslotWeb.Brands.SalesRoom

  test "renders the hero as a heading, in the visitor's language" do
    english = render_component(&SalesRoom.panel/1, profile: %{username: "markus"}, locale: "en")
    german = render_component(&SalesRoom.panel/1, profile: %{username: "markus"}, locale: "de")

    assert english =~
             ~s(<h2 class="room__hero">Strategy grounded in reality. Execution built in.</h2>)

    refute english =~ ~s(<p class="room__hero">)

    assert german =~
             ~s(<h2 class="room__hero">Strategie, die zur Realität passt. Umsetzung inklusive.</h2>)

    refute german =~ ~s(<p class="room__hero">)
  end
end
