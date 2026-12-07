defmodule Tymeslot.SalesRooms.Embeds do
  @moduledoc """
  Turns a video link into an embed address on an allowlist.

  Only YouTube, Vimeo and Loom are accepted. The returned address is built
  here, never taken from the pasted link, so a visitor frame cannot be
  pointed at an arbitrary host.
  """

  @youtube_id ~r/^[A-Za-z0-9_-]{11}$/
  @vimeo_id ~r/^[0-9]{6,12}$/
  @loom_id ~r/^[a-f0-9]{32}$/

  @type embed :: %{provider: :youtube | :vimeo | :loom, src: String.t()}

  @doc "An embed address for a supported video link, or `:error`."
  @spec parse(term()) :: {:ok, embed()} | :error
  def parse(url) when is_binary(url) do
    with {:ok, uri} <- URI.new(String.trim(url)),
         true <- uri.scheme in ["https"],
         host when is_binary(host) <- uri.host && String.downcase(uri.host) do
      parse_host(host, uri)
    else
      _other -> :error
    end
  end

  def parse(_url), do: :error

  defp parse_host(host, uri) when host in ["youtu.be"] do
    youtube_id(String.trim_leading(uri.path || "", "/"))
  end

  defp parse_host(host, uri)
       when host in [
              "www.youtube.com",
              "youtube.com",
              "www.youtube-nocookie.com",
              "m.youtube.com"
            ] do
    cond do
      String.starts_with?(uri.path || "", "/embed/") ->
        youtube_id(String.replace_prefix(uri.path, "/embed/", ""))

      String.starts_with?(uri.path || "", "/shorts/") ->
        youtube_id(path_head(String.replace_prefix(uri.path, "/shorts/", "")))

      uri.path in [nil, "", "/watch"] ->
        youtube_id(query_value(uri.query, "v"))

      true ->
        :error
    end
  end

  defp parse_host(host, uri) when host in ["vimeo.com", "www.vimeo.com", "player.vimeo.com"] do
    id =
      (uri.path || "")
      |> String.split("/", trim: true)
      |> Enum.find(&Regex.match?(@vimeo_id, &1))

    if id,
      do: {:ok, %{provider: :vimeo, src: "https://player.vimeo.com/video/" <> id}},
      else: :error
  end

  defp parse_host(host, uri) when host in ["www.loom.com", "loom.com"] do
    case String.split(uri.path || "", "/", trim: true) do
      [kind, id | _rest] when kind in ["share", "embed"] ->
        loom_id(id)

      _other ->
        :error
    end
  end

  defp parse_host(_host, _uri), do: :error

  defp youtube_id(id) do
    id = id |> to_string() |> String.split(~r/[?&#]/, parts: 2) |> hd()

    if Regex.match?(@youtube_id, id) do
      {:ok, %{provider: :youtube, src: "https://www.youtube-nocookie.com/embed/" <> id}}
    else
      :error
    end
  end

  defp loom_id(id) do
    if Regex.match?(@loom_id, id) do
      {:ok, %{provider: :loom, src: "https://www.loom.com/embed/" <> id}}
    else
      :error
    end
  end

  defp path_head(path), do: path |> String.split("/", parts: 2) |> hd()

  defp query_value(nil, _key), do: nil

  defp query_value(query, key) do
    query
    |> URI.decode_query()
    |> Map.get(key)
  end
end
