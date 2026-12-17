defmodule Tymeslot.Demo.CopyTest do
  use ExUnit.Case, async: true
  @moduletag :i18n

  alias Tymeslot.Demo.Copy

  test "German demo copy comes from gettext" do
    Gettext.put_locale(TymeslotWeb.Gettext, "de")

    assert Copy.translate("Intro call") == "Kennenlerngespräch"
    assert Copy.translate("Video call") == "Videoanruf"
    assert Copy.translate("A short first call.") == "Ein kurzes erstes Gespräch."
    assert Copy.translate("What is this about?") == "Worum geht es?"
    assert Copy.translate("Follow-up") == "Folgetermin"

    assert Copy.translate("A longer follow-up, shared by link only.") ==
             "Ein längeres Folgegespräch, nur per Link."

    assert Copy.translate("What should we pick up?") == "Woran sollen wir anknüpfen?"
  end

  test "English stays the source string" do
    Gettext.put_locale(TymeslotWeb.Gettext, "en")
    assert Copy.translate("Intro call") == "Intro call"
    assert Copy.translate("Video call") == "Video call"
    assert Copy.translate("A note the host wrote") == "A note the host wrote"
  end

  test "a page that is not the demo keeps the stored wording" do
    types = [%{name: "Intro call", description: "A short first call.", locations: []}]
    assert Copy.maybe_types(types, %{username: "someone-else"}) == types
  end
end
