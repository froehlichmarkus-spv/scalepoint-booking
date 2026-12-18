defmodule Tymeslot.Demo.Copy do
  @moduledoc """
  Demo-page texts that are stored in English and shown through gettext.

  A showcase booking page keeps meeting-type names, descriptions, questions
  and place labels as the English source. Rendering them with `translate/1`
  is what makes the German page German. A host's own wording is left as they
  wrote it.
  """

  use Gettext, backend: TymeslotWeb.Gettext

  alias Tymeslot.Demo
  alias Tymeslot.Demo.Showcase

  @doc """
  Translates `types` when `profile` is the public demo page.
  """
  @spec maybe_types([map()], map() | nil) :: [map()]
  def maybe_types(types, profile) when is_list(types) do
    if demo_page?(profile), do: Enum.map(types, &translate_type/1), else: types
  end

  def maybe_types(types, _profile), do: types

  @doc """
  Translates one meeting type when `profile` is the public demo page.

  The page's list goes through `maybe_types/2`. Choosing a type looks it up
  again, so that path translates here too: the form question is read from
  the chosen type, not from the list.
  """
  @spec maybe_type(map(), map() | nil) :: map()
  def maybe_type(type, profile) when is_map(type) do
    [translated] = maybe_types([type], profile)
    translated
  end

  @doc "One known demo string in the current locale; anything else unchanged."
  @spec translate(term()) :: term()
  def translate("Intro call"), do: dgettext("meeting_types", "Intro call")
  def translate("Video call"), do: dgettext("booking", "Video call")
  def translate("A short first call."), do: dgettext("booking", "A short first call.")
  def translate("What is this about?"), do: dgettext("booking", "What is this about?")
  def translate("Follow-up"), do: dgettext("booking", "Follow-up")

  def translate("A longer follow-up, shared by link only."),
    do: dgettext("booking", "A longer follow-up, shared by link only.")

  def translate("What should we pick up?"), do: dgettext("booking", "What should we pick up?")

  def translate("A short first conversation. See how a guest picks a time."),
    do: dgettext("meeting_types", "A short first conversation. See how a guest picks a time.")

  def translate("What would you like to talk about?"),
    do: dgettext("meeting_types", "What would you like to talk about?")

  def translate(other), do: other

  # The showcase provider answers `demo_profile?/1` with the no-op and names
  # its page with `Showcase.profile?/1`. Both are a public demo page.
  defp demo_page?(profile) do
    Demo.demo_profile?(profile) or Showcase.profile?(profile)
  end

  defp translate_type(type) when is_map(type) do
    type
    |> translate_key(:name)
    |> translate_key(:description)
    |> translate_key(:locations, &translate_locations/1)
    |> translate_key(:custom_fields, &translate_fields/1)
  end

  defp translate_key(map, key, fun \\ &translate/1) do
    if Map.has_key?(map, key), do: Map.update!(map, key, fun), else: map
  end

  defp translate_locations(locations) when is_list(locations) do
    Enum.map(locations, fn location ->
      location
      |> translate_key(:label)
      |> translate_key(:details)
    end)
  end

  defp translate_locations(other), do: other

  defp translate_fields(fields) when is_list(fields) do
    Enum.map(fields, fn field ->
      field
      |> translate_key(:label)
      |> translate_key(:help_text)
    end)
  end

  defp translate_fields(other), do: other
end
