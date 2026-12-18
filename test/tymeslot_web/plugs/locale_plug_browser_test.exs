defmodule TymeslotWeb.Plugs.LocalePlugBrowserTest do
  @moduledoc """
  First-visit language detection for Outreach OS.

  A browser whose preferred language is `de*` gets German. Anything else
  gets English. A manual choice, stored in the `bd_locale` cookie and the
  session, overrides that and is not forgotten when the header changes.
  `navigator.languages` arrives as the `bd_nav` cookie and is used only when
  the header itself is absent.
  """
  use TymeslotWeb.ConnCase, async: true
  @moduletag :i18n
  @moduletag :plugs

  alias Tymeslot.Locales
  alias TymeslotWeb.Plugs.LocalePlug

  test "de, de-DE and de-AT are German; every other preferred language is English" do
    assert Locales.interface_locale(["de"]) == "de"
    assert Locales.interface_locale(["de-DE", "en"]) == "de"
    assert Locales.interface_locale(["DE_at"]) == "de"
    assert Locales.interface_locale(["fr-FR", "de"]) == "en"
    assert Locales.interface_locale(["en-US"]) == "en"
    assert Locales.interface_locale(["ja"]) == "en"
  end

  test "the plug applies that rule and does not remember a detected language", %{conn: conn} do
    conn =
      conn
      |> Map.put(:params, %{})
      |> fetch_session()
      |> put_req_header("accept-language", "de-CH,fr;q=0.8")
      |> LocalePlug.call(surface: :admin)

    assert conn.assigns.locale == "de"
    assert get_session(conn, :chosen_locale) == nil
    refute Map.has_key?(conn.resp_cookies, "bd_locale")
  end

  test "a manual choice is stored in the cookie and beats a later header", %{conn: conn} do
    conn =
      conn
      |> Map.put(:params, %{"locale" => "de"})
      |> fetch_session()
      |> put_req_header("accept-language", "en-US")
      |> LocalePlug.call(surface: :admin)

    assert conn.resp_cookies["bd_locale"].value == "de"
    assert get_session(conn, :chosen_locale) == "de"

    next =
      build_conn()
      |> put_req_cookie("bd_locale", "de")
      |> put_req_header("accept-language", "fr-FR")
      |> init_test_session(%{})
      |> Map.put(:params, %{})
      |> fetch_session()
      |> fetch_cookies()
      |> LocalePlug.call(surface: :admin)

    assert next.assigns.locale == "de"
    assert Gettext.get_locale(TymeslotWeb.Gettext) == "de"
  end

  test "navigator.languages fills in when the header is missing", %{conn: conn} do
    conn =
      conn
      |> put_req_cookie("bd_nav", "de")
      |> Map.put(:params, %{})
      |> fetch_session()
      |> fetch_cookies()
      |> LocalePlug.call(surface: :admin)

    assert conn.assigns.locale == "de"
    assert get_session(conn, :chosen_locale) == nil
  end

  test "a manual cookie beats navigator.languages", %{conn: conn} do
    conn =
      conn
      |> put_req_cookie("bd_locale", "en")
      |> put_req_cookie("bd_nav", "de")
      |> Map.put(:params, %{})
      |> fetch_session()
      |> fetch_cookies()
      |> LocalePlug.call(surface: :admin)

    assert conn.assigns.locale == "en"
  end

  test "locale=auto forgets the manual choice so the browser decides again", %{conn: conn} do
    conn =
      conn
      |> put_req_cookie("bd_locale", "de")
      |> Map.put(:params, %{"locale" => "auto"})
      |> init_test_session(%{chosen_locale: "de"})
      |> fetch_session()
      |> fetch_cookies()
      |> put_req_header("accept-language", "en-GB")
      |> LocalePlug.call(surface: :admin)

    assert conn.assigns.locale == "en"
    assert get_session(conn, :chosen_locale) == nil
    assert conn.resp_cookies["bd_locale"].max_age == 0
  end
end
