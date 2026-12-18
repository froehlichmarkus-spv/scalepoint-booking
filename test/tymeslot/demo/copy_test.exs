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

    assert Copy.translate("A short first conversation. See how a guest picks a time.") ==
             "Ein kurzes erstes Gespräch. Schau dir an, wie ein Gast eine Zeit wählt."

    assert Copy.translate("What would you like to talk about?") == "Worüber möchtest du sprechen?"
  end

  test "English stays the source string" do
    Gettext.put_locale(TymeslotWeb.Gettext, "en")
    assert Copy.translate("Intro call") == "Intro call"
    assert Copy.translate("Video call") == "Video call"
    assert Copy.translate("A note the host wrote") == "A note the host wrote"

    assert Copy.translate("A short first conversation. See how a guest picks a time.") ==
             "A short first conversation. See how a guest picks a time."

    assert Copy.translate("What would you like to talk about?") ==
             "What would you like to talk about?"
  end

  test "a page that is not the demo keeps the stored wording" do
    types = [%{name: "Intro call", description: "A short first call.", locations: []}]
    assert Copy.maybe_types(types, %{username: "someone-else"}) == types
  end
end
