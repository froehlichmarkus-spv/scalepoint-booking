defmodule TymeslotWeb.AuthLive.LegalFooterTest do
  @moduledoc """
  The login and sign-up screens link all four house legal pages, each as an
  absolute URL on the legal site, never a path on the booking host.
  """
  use TymeslotWeb.LiveCase, async: false

  @moduletag :auth
  @moduletag :live

  @legal "https://scalepoint-ventures.com/growthos/legal/"

  for path <- ["/auth/login", "/auth/signup"] do
    test "#{path} links terms, privacy, DPA and the legal notice", %{conn: conn} do
      {:ok, _view, html} = live(conn, unquote(path))

      for page <- ~w(terms privacy dpa notice) do
        assert html =~ ~s(href="#{@legal}#{page}")
      end

      refute html =~ ~s(href="/growthos/legal/)
      refute html =~ "/legal/imprint"
    end
  end
end
