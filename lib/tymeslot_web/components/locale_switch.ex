defmodule TymeslotWeb.Components.LocaleSwitch do
  @moduledoc """
  The manual DE | EN switch. The link sets `?locale=`, which
  `TymeslotWeb.Plugs.LocalePlug` remembers in the cookie and the session,
  and on the signed-in app in the profile. It overrides browser detection.
  """

  use Phoenix.Component
  use Gettext, backend: TymeslotWeb.Gettext

  @doc "DE and EN links. `href=\"?locale=\"` keeps the current path."
  @spec locale_switch(map()) :: Phoenix.LiveView.Rendered.t()
  def locale_switch(assigns) do
    locale = Gettext.get_locale(TymeslotWeb.Gettext)

    assigns = assign(assigns, :locale, locale)

    ~H"""
    <nav class="locale-switch" aria-label={dgettext("common", "Language")}>
      <a href="?locale=de" hreflang="de" lang="de" aria-current={@locale == "de" && "true"}>DE</a>
      <span aria-hidden="true">|</span>
      <a href="?locale=en" hreflang="en" lang="en" aria-current={@locale == "en" && "true"}>EN</a>
    </nav>
    """
  end
end
