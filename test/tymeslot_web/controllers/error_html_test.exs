defmodule TymeslotWeb.ErrorHTMLTest do
  use TymeslotWeb.ConnCase, async: true

  @moduletag :i18n

  import Phoenix.Template, only: [render_to_string: 4]

  test "the 404 page declares the locale it is rendered in" do
    html =
      Gettext.with_locale(TymeslotWeb.Gettext, "de", fn ->
        render_to_string(TymeslotWeb.ErrorHTML, "404", "html", [])
      end)

    assert html =~ ~s(<html lang="de">)
  end

  test "the error pages name the logo from the text on it" do
    for template <- ["404", "500"] do
      html = render_to_string(TymeslotWeb.ErrorHTML, template, "html", [])

      refute html =~ "aria-label=",
             "#{template} must not replace the visible wordmark and byline with a shorter name"
    end
  end
end
