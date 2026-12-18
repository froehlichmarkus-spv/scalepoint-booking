defmodule TymeslotWeb.Plugs.LocalePlugSurfaceTest do
  # async: false — sets the global :admin_default_locale / :booking_default_locale
  # application env, which every other test's locale resolution also reads.
  use TymeslotWeb.ConnCase, async: false
  @moduletag :utils
  @moduletag :plugs

  alias TymeslotWeb.Plugs.LocalePlug

  @surface_keys [:admin_default_locale, :booking_default_locale]

  setup do
    originals =
      Map.new(@surface_keys, fn key -> {key, Application.get_env(:tymeslot, key)} end)

    on_exit(fn ->
      Enum.each(originals, fn
        {key, nil} -> Application.delete_env(:tymeslot, key)
        {key, value} -> Application.put_env(:tymeslot, key, value)
      end)
    end)

    # Distinct per surface so a plug that ignored `:surface` could not pass by
    # coincidence: the two fallbacks can never be confused for one another.
    Application.put_env(:tymeslot, :admin_default_locale, "de")
    Application.put_env(:tymeslot, :booking_default_locale, "fr")

    :ok
  end

  defp resolve(opts, req_headers \\ []) do
    Enum.reduce(req_headers, build_conn(), fn {k, v}, conn -> put_req_header(conn, k, v) end)
    |> init_test_session(%{})
    |> Map.put(:params, %{})
    |> fetch_session()
    |> LocalePlug.call(opts)
  end

  describe "the surface option selects which fallback ends the chain" do
    test "surface: :admin falls back to the admin default" do
      assert resolve(surface: :admin).assigns.locale == "de"
    end

    test "surface: :booking falls back to the booking default" do
      assert resolve(surface: :booking).assigns.locale == "fr"
    end

    test "an unconfigured plug falls back to the booking default" do
      # The public surface is the safe way to be wrong: the plug is mounted on
      # public pipelines too, so an omitted option must not hand a visitor the
      # language the dashboard was configured for.
      assert resolve([]).assigns.locale == "fr"
    end
  end

  describe "the fallback never outranks a detected locale" do
    test "a German Accept-Language wins over the admin fallback" do
      conn = resolve([surface: :admin], [{"accept-language", "de-AT,en;q=0.8"}])

      assert conn.assigns.locale == "de"
    end

    test "any non-German Accept-Language is English, ahead of the admin fallback" do
      conn = resolve([surface: :admin], [{"accept-language", "fr-FR,fr;q=0.9"}])

      assert conn.assigns.locale == "en"
      assert conn.assigns.browser_locales == ["en"]
    end

    test "a supported Accept-Language wins over the booking fallback" do
      conn = resolve([surface: :booking], [{"accept-language", "de"}])

      assert conn.assigns.locale == "de"
    end

    test "an explicit locale param wins over the surface fallback" do
      conn =
        build_conn()
        |> init_test_session(%{})
        |> Map.put(:params, %{"locale" => "it"})
        |> fetch_session()
        |> LocalePlug.call(surface: :admin)

      assert conn.assigns.locale == "it"
    end

    test "an Accept-Language with no German tag is English, not the surface fallback" do
      conn = resolve([surface: :admin], [{"accept-language", "ja,nl;q=0.8"}])

      assert conn.assigns.locale == "en"
    end
  end

  describe "a fallback is never remembered" do
    test "the admin fallback does not leak into a booking page in the same session" do
      admin = resolve(surface: :admin)
      assert admin.assigns.locale == "de"

      booking =
        build_conn()
        |> init_test_session(get_session(admin))
        |> Map.put(:params, %{})
        |> fetch_session()
        |> LocalePlug.call(surface: :booking)

      assert booking.assigns.locale == "fr"
    end

    test "a changed fallback reaches a session that already resolved the old one" do
      conn = resolve(surface: :booking)
      assert conn.assigns.locale == "fr"

      Application.put_env(:tymeslot, :booking_default_locale, "it")

      conn =
        build_conn()
        |> init_test_session(get_session(conn))
        |> Map.put(:params, %{})
        |> fetch_session()
        |> LocalePlug.call(surface: :booking)

      assert conn.assigns.locale == "it"
    end
  end

  describe "each surface remembers its own choice" do
    defp call(session, opts, params \\ %{}) do
      build_conn()
      |> init_test_session(session)
      |> Map.put(:params, params)
      |> fetch_session()
      |> put_req_header("accept-language", "en")
      |> LocalePlug.call(opts)
    end

    @app [surface: :admin, prefer_user_locale: true]

    test "a booking page's pick does not change the app's language" do
      booking = call(%{}, [surface: :booking], %{"locale" => "de"})
      assert booking.assigns.locale == "de"

      app =
        build_conn()
        |> init_test_session(get_session(booking))
        |> Map.put(:params, %{})
        |> fetch_session()
        |> assign(:current_user, %{locale: nil})
        |> put_req_header("accept-language", "en")
        |> LocalePlug.call(@app)

      # The session alone keeps the browser's en. The booking pick is not
      # copied into `:chosen_locale`. The `bd_locale` cookie, which this
      # request does not send, is what carries that pick to the app.
      assert app.assigns.locale == "en"
      assert app.assigns.ambient_locale == "en"
      assert app.assigns.locale_choice == nil
    end

    test "a booking page's pick is stored in the cookie the app reads" do
      booking = call(%{}, [surface: :booking], %{"locale" => "de"})
      cookie = booking.resp_cookies["bd_locale"]
      assert cookie.value == "de"
      assert cookie.path == "/"
      assert cookie.http_only == false
      assert cookie.same_site == "Lax"
      assert cookie.max_age == 60 * 60 * 24 * 400

      app =
        build_conn()
        |> put_req_cookie("bd_locale", "en")
        |> init_test_session(%{})
        |> Map.put(:params, %{})
        |> fetch_session()
        |> fetch_cookies()
        |> assign(:current_user, %{locale: nil})
        |> put_req_header("accept-language", "de-DE")
        |> LocalePlug.call(@app)

      assert app.assigns.locale == "en"
      assert app.assigns.locale_choice == "en"

      dashboard =
        build_conn()
        |> Map.put(:request_path, "/dashboard/overview")
        |> put_req_cookie("bd_locale", "de")
        |> init_test_session(%{})
        |> Map.put(:params, %{})
        |> fetch_session()
        |> fetch_cookies()
        |> assign(:current_user, %{id: 1, locale: nil})
        |> put_req_header("accept-language", "en")
        |> LocalePlug.call(@app)

      assert dashboard.assigns.locale == "en"
      assert dashboard.assigns.locale_choice == nil
    end

    test "a booking page remembers its own pick on the next visit" do
      first = call(%{}, [surface: :booking], %{"locale" => "de"})

      assert call(get_session(first), surface: :booking).assigns.locale == "de"
    end

    test "the app remembers its own pick" do
      first = call(%{}, @app, %{"locale" => "it"})

      assert call(get_session(first), @app).assigns.locale == "it"
    end

    test "a pick made in the app still reaches booking pages" do
      first = call(%{}, @app, %{"locale" => "it"})

      assert call(get_session(first), surface: :booking).assigns.locale == "it"
    end

    test "a booking page's own pick wins over the app's" do
      session = %{chosen_locale: "it", booking_chosen_locale: "de"}

      assert call(session, surface: :booking).assigns.locale == "de"
      assert call(session, @app).assigns.locale == "it"
    end

    test "an unsupported booking pick falls through to the app's" do
      session = %{chosen_locale: "it", booking_chosen_locale: "xx"}

      assert call(session, surface: :booking).assigns.locale == "it"
    end
  end
end
