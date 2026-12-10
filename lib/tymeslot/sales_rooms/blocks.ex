defmodule Tymeslot.SalesRooms.Blocks do
  @moduledoc """
  The ordered blocks a host keeps on a booking page, and the subset a visitor
  is allowed to see.

  Testimonials and logos are empty until the host writes their own. Nothing
  in here invents a customer, a quote or a logo.
  """

  alias Ecto.UUID
  alias Tymeslot.SalesRooms.Embeds

  @types ~w(hero offer gallery video brochure testimonials logos faq cta)

  @text_limits %{
    "headline" => 120,
    "subline" => 280,
    "label" => 40,
    "url" => 500,
    "alt" => 160,
    "name" => 80,
    "quote" => 400,
    "question" => 160,
    "answer" => 600,
    "file_name" => 120,
    "point" => 160
  }

  @list_limits %{
    "offer" => 5,
    "gallery" => 8,
    "brochure" => 5,
    "testimonials" => 6,
    "logos" => 8,
    "faq" => 8
  }

  @image_path ~r/\Asales_rooms\/[0-9]+\/images\/[0-9a-f-]+\.(jpg|jpeg|png|webp)\z/
  @pdf_path ~r/\Asales_rooms\/[0-9]+\/documents\/[0-9a-f-]+\.pdf\z/

  @doc "Block types in display order."
  @spec types() :: [String.t()]
  def types, do: @types

  @doc "A room with every block present and switched off."
  @spec defaults() :: [map()]
  def defaults, do: Enum.map(@types, &blank/1)

  @doc "Drops anything that is not a known block and restores missing ones."
  @spec normalize(term()) :: [map()]
  def normalize(blocks) when is_list(blocks) do
    known =
      blocks
      |> Enum.filter(&is_map/1)
      |> Map.new(fn block -> {block["type"] || block["id"], block} end)

    blocks
    |> Enum.filter(&is_map/1)
    |> Enum.map(&(&1["type"] || &1["id"]))
    |> Enum.filter(&(&1 in @types))
    |> Enum.uniq()
    |> then(fn seen -> seen ++ Enum.reject(@types, &(&1 in seen)) end)
    |> Enum.map(fn type ->
      known
      |> Map.get(type, %{})
      |> normalize_one(type)
    end)
  end

  def normalize(_blocks), do: defaults()

  @doc "Moves `id` one step up or down. An unknown id or edge is unchanged."
  @spec move([map()], String.t(), String.t()) :: [map()]
  def move(blocks, id, direction) when direction in ["up", "down"] do
    blocks = normalize(blocks)
    index = Enum.find_index(blocks, &(&1["id"] == id))

    cond do
      index == nil -> blocks
      direction == "up" and index == 0 -> blocks
      direction == "down" and index == length(blocks) - 1 -> blocks
      true -> swap(blocks, index, if(direction == "up", do: index - 1, else: index + 1))
    end
  end

  def move(blocks, _id, _direction), do: normalize(blocks)

  @doc "Flips the shown flag of one block."
  @spec toggle([map()], String.t()) :: [map()]
  def toggle(blocks, id) do
    blocks
    |> normalize()
    |> Enum.map(fn block ->
      if block["id"] == id, do: Map.update!(block, "enabled", &(not &1)), else: block
    end)
  end

  @doc "Writes the text fields of one block. A video link that is not on the allowlist is refused."
  @spec put_text([map()], String.t(), map()) :: {:ok, [map()]} | {:error, :video | :unknown}
  def put_text(blocks, id, params) when is_map(params) do
    blocks = normalize(blocks)

    case Enum.find(blocks, &(&1["id"] == id)) do
      nil ->
        {:error, :unknown}

      block ->
        case fill(block, params) do
          {:ok, filled} -> {:ok, replace(blocks, filled)}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  @doc "Appends an image the host described. The path must already be one this app stored."
  @spec add_image([map()], String.t(), String.t(), String.t()) ::
          {:ok, [map()]} | {:error, :alt | :limit | :path | :unknown}
  def add_image(blocks, "gallery", path, alt),
    do: add_media(blocks, "gallery", "images", path, alt, @image_path)

  def add_image(blocks, "logos", path, alt),
    do: add_media(blocks, "logos", "images", path, alt, @image_path)

  def add_image(_blocks, _type, _path, _alt), do: {:error, :unknown}

  @doc "Sets the hero picture. The path must already be one this app stored."
  @spec set_hero_image([map()], String.t(), String.t()) :: {:ok, [map()]} | {:error, :alt | :path}
  def set_hero_image(blocks, path, alt) do
    blocks = normalize(blocks)
    block = Enum.find(blocks, &(&1["id"] == "hero"))
    label = clip(alt, "alt")

    cond do
      not Regex.match?(@image_path, path) -> {:error, :path}
      label == "" -> {:error, :alt}
      true -> {:ok, replace(blocks, Map.put(block, "image", image_entry(path, label)))}
    end
  end

  @doc "Appends a brochure. The path must already be one this app stored."
  @spec add_brochure([map()], String.t(), String.t()) ::
          {:ok, [map()]} | {:error, :name | :limit | :path}
  def add_brochure(blocks, path, name) do
    blocks = normalize(blocks)
    block = Enum.find(blocks, &(&1["id"] == "brochure"))
    files = block["files"]
    label = clip(name, "file_name")

    cond do
      not Regex.match?(@pdf_path, path) -> {:error, :path}
      label == "" -> {:error, :name}
      length(files) >= @list_limits["brochure"] -> {:error, :limit}
      true -> {:ok, replace(blocks, Map.put(block, "files", files ++ [file_entry(path, label)]))}
    end
  end

  @doc "Removes one gallery image, logo or brochure by its id."
  @spec remove_media([map()], String.t(), String.t()) :: [map()]
  def remove_media(blocks, type, media_id) when type in ["gallery", "logos", "brochure"] do
    blocks = normalize(blocks)

    Enum.map(blocks, fn block ->
      if block["id"] == type do
        key = if type == "brochure", do: "files", else: "images"
        Map.update!(block, key, fn items -> Enum.reject(items, &(&1["id"] == media_id)) end)
      else
        block
      end
    end)
  end

  def remove_media(blocks, _type, _media_id), do: normalize(blocks)

  @doc "Blocks a visitor may see: switched on, and carrying something the host wrote."
  @spec presentable([map()]) :: [map()]
  def presentable(blocks) do
    blocks
    |> normalize()
    |> Enum.filter(&(&1["enabled"] and present?(&1)))
    |> Enum.map(&public_view/1)
  end

  @doc "The relative upload path of one brochure on this room, when the block is visible."
  @spec brochure_path([map()], String.t()) :: String.t() | nil
  def brochure_path(blocks, file_id) do
    case Enum.find(presentable(blocks), &(&1["type"] == "brochure")) do
      nil -> nil
      block -> Enum.find_value(block["files"], &if(&1["id"] == file_id, do: &1["path"]))
    end
  end

  defp add_media(blocks, type, key, path, alt, pattern) do
    blocks = normalize(blocks)
    block = Enum.find(blocks, &(&1["id"] == type))
    items = block[key]
    label = clip(alt, "alt")

    cond do
      not Regex.match?(pattern, path) -> {:error, :path}
      label == "" -> {:error, :alt}
      length(items) >= @list_limits[type] -> {:error, :limit}
      true -> {:ok, replace(blocks, Map.put(block, key, items ++ [image_entry(path, label)]))}
    end
  end

  defp blank(type) do
    Map.merge(%{"id" => type, "type" => type, "enabled" => false}, blank_fields(type))
  end

  defp blank_fields("hero"), do: %{"headline" => "", "subline" => "", "image" => nil}
  defp blank_fields("offer"), do: %{"points" => []}
  defp blank_fields("gallery"), do: %{"images" => []}
  defp blank_fields("video"), do: %{"url" => ""}
  defp blank_fields("brochure"), do: %{"files" => []}
  defp blank_fields("testimonials"), do: %{"items" => []}
  defp blank_fields("logos"), do: %{"images" => []}
  defp blank_fields("faq"), do: %{"items" => []}
  defp blank_fields("cta"), do: %{"label" => ""}

  defp normalize_one(raw, type) do
    base = blank(type)

    base
    |> Map.put("enabled", raw["enabled"] == true)
    |> copy_text(raw)
    |> copy_lists(raw)
    |> copy_hero_image(raw)
    |> copy_i18n(raw)
  end

  # Optional visitor-language copy. The editor keeps the original; the public
  # page reads `i18n` for the visitor's language when a host has written it.
  defp copy_i18n(block, raw) do
    case raw["i18n"] do
      %{} = locales ->
        kept =
          locales
          |> Map.new(fn
            {locale, %{} = texts} when is_binary(locale) ->
              {locale, keep_i18n(texts)}

            {locale, _other} ->
              {locale, %{}}
          end)
          |> Map.reject(fn {_locale, texts} -> texts == %{} end)

        if kept == %{}, do: block, else: Map.put(block, "i18n", kept)

      _missing ->
        block
    end
  end

  defp keep_i18n(texts) do
    kept =
      texts
      |> Map.take(["headline", "subline", "label", "points", "items"])
      |> Enum.reject(fn
        {_key, value} when is_binary(value) -> String.trim(value) == ""
        {"points", value} -> not is_list(value)
        {"items", value} -> not is_list(value)
        _other -> true
      end)
      |> Map.new()

    case keep_image_copies(texts["images"]) do
      [] -> kept
      images -> Map.put(kept, "images", images)
    end
  end

  defp keep_image_copies(images) when is_list(images) do
    images
    |> Enum.map(fn
      %{"alt" => alt} = image when is_binary(alt) ->
        alt = String.trim(alt)

        if alt == "" do
          nil
        else
          copy = %{"alt" => clip(alt, "alt")}

          if is_binary(image["path"]) and image["path"] != "" do
            Map.put(copy, "path", image["path"])
          else
            copy
          end
        end

      _other ->
        nil
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp keep_image_copies(_images), do: []

  defp copy_hero_image(%{"type" => "hero"} = block, raw) do
    Map.put(block, "image", image_from(raw["image"]))
  end

  defp copy_hero_image(block, _raw), do: block

  defp copy_text(block, raw) do
    Enum.reduce(["headline", "subline", "url", "label"], block, fn key, acc ->
      if Map.has_key?(acc, key), do: Map.put(acc, key, clip(raw[key], key)), else: acc
    end)
  end

  defp copy_lists(block, raw) do
    block
    |> put_points(raw["points"])
    |> put_images("images", raw["images"])
    |> put_files(raw["files"])
    |> put_quotes(raw["items"])
    |> put_questions(raw["items"])
  end

  defp put_points(block, points) when is_list(points) and is_map_key(block, "points") do
    Map.put(
      block,
      "points",
      points
      |> Enum.map(&clip(&1, "point"))
      |> Enum.reject(&(&1 == ""))
      |> Enum.take(@list_limits["offer"])
    )
  end

  defp put_points(block, _points), do: block

  defp put_images(block, key, images) when is_list(images) and is_map_key(block, key) do
    Map.put(
      block,
      key,
      images
      |> Enum.map(&image_from/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.take(@list_limits[block["type"]])
    )
  end

  defp put_images(block, _key, _images), do: block

  defp put_files(%{"type" => "brochure"} = block, files) when is_list(files) do
    Map.put(
      block,
      "files",
      files
      |> Enum.map(&file_from/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.take(@list_limits["brochure"])
    )
  end

  defp put_files(block, _files), do: block

  defp put_quotes(%{"type" => "testimonials"} = block, items) when is_list(items) do
    Map.put(
      block,
      "items",
      items
      |> Enum.map(&quote_from/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.take(@list_limits["testimonials"])
    )
  end

  defp put_quotes(block, _items), do: block

  defp put_questions(%{"type" => "faq"} = block, items) when is_list(items) do
    Map.put(
      block,
      "items",
      items
      |> Enum.map(&question_from/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.take(@list_limits["faq"])
    )
  end

  defp put_questions(block, _items), do: block

  defp fill(%{"type" => "video"} = block, params) do
    url = clip(params["url"], "url")

    cond do
      url == "" -> {:ok, Map.put(block, "url", "")}
      match?({:ok, _embed}, Embeds.parse(url)) -> {:ok, Map.put(block, "url", url)}
      true -> {:error, :video}
    end
  end

  defp fill(block, params) do
    {:ok,
     block
     |> maybe_put("headline", params["headline"])
     |> maybe_put("subline", params["subline"])
     |> maybe_put("label", params["label"])
     |> maybe_points(params["points"])
     |> maybe_quotes(params["items"])
     |> maybe_questions(params["items"])}
  end

  defp maybe_put(block, key, value) do
    if Map.has_key?(block, key) and is_binary(value),
      do: Map.put(block, key, clip(value, key)),
      else: block
  end

  defp maybe_points(%{"type" => "offer"} = block, points) when is_binary(points) do
    cleaned =
      points
      |> String.split(["\n", "\r"], trim: true)
      |> Enum.map(&clip(&1, "point"))
      |> Enum.reject(&(&1 == ""))
      |> Enum.take(@list_limits["offer"])

    Map.put(block, "points", cleaned)
  end

  defp maybe_points(block, _points), do: block

  defp maybe_quotes(%{"type" => "testimonials"} = block, items)
       when is_map(items) or is_list(items) do
    Map.put(
      block,
      "items",
      rows(items)
      |> Enum.map(&quote_from/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.take(@list_limits["testimonials"])
    )
  end

  defp maybe_quotes(block, _items), do: block

  defp maybe_questions(%{"type" => "faq"} = block, items) when is_map(items) or is_list(items) do
    Map.put(
      block,
      "items",
      rows(items)
      |> Enum.map(&question_from/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.take(@list_limits["faq"])
    )
  end

  defp maybe_questions(block, _items), do: block

  defp rows(items) when is_list(items), do: items

  defp rows(items) when is_map(items) do
    items
    |> Enum.sort_by(fn {key, _value} -> to_string(key) end)
    |> Enum.map(fn {_key, value} -> value end)
  end

  defp present?(%{"type" => "hero", "headline" => headline}), do: headline != ""
  defp present?(%{"type" => "offer", "points" => points}), do: points != []
  defp present?(%{"type" => "gallery", "images" => images}), do: images != []
  defp present?(%{"type" => "video", "url" => url}), do: match?({:ok, _embed}, Embeds.parse(url))
  defp present?(%{"type" => "brochure", "files" => files}), do: files != []
  defp present?(%{"type" => "testimonials", "items" => items}), do: items != []
  defp present?(%{"type" => "logos", "images" => images}), do: images != []
  defp present?(%{"type" => "faq", "items" => items}), do: items != []
  defp present?(%{"type" => "cta", "label" => label}), do: label != ""
  defp present?(_block), do: false

  defp public_view(%{"type" => "video", "url" => url} = block) do
    {:ok, embed} = Embeds.parse(url)
    Map.put(block, "src", embed.src)
  end

  defp public_view(block), do: block

  defp image_from(%{"path" => path, "alt" => alt} = raw) do
    if Regex.match?(@image_path, path) and clip(alt, "alt") != "" do
      %{"id" => id_of(raw), "path" => path, "alt" => clip(alt, "alt")}
    end
  end

  defp image_from(_other), do: nil

  defp file_from(%{"path" => path, "name" => name} = raw) do
    if Regex.match?(@pdf_path, path) and clip(name, "file_name") != "" do
      %{"id" => id_of(raw), "path" => path, "name" => clip(name, "file_name")}
    end
  end

  defp file_from(_other), do: nil

  defp quote_from(%{"quote" => words, "name" => name}) do
    words = clip(words, "quote")
    name = clip(name, "name")
    if words != "" and name != "", do: %{"quote" => words, "name" => name}
  end

  defp quote_from(_other), do: nil

  defp question_from(%{"question" => question, "answer" => answer}) do
    question = clip(question, "question")
    answer = clip(answer, "answer")
    if question != "" and answer != "", do: %{"question" => question, "answer" => answer}
  end

  defp question_from(_other), do: nil

  defp image_entry(path, alt), do: %{"id" => UUID.generate(), "path" => path, "alt" => alt}

  defp file_entry(path, name), do: %{"id" => UUID.generate(), "path" => path, "name" => name}

  defp id_of(%{"id" => id}) when is_binary(id) and id != "", do: id
  defp id_of(_raw), do: UUID.generate()

  defp clip(value, key) when is_binary(value) do
    value
    |> String.trim()
    |> String.replace(~r/[\r\n\t]+/u, " ")
    |> String.slice(0, @text_limits[key])
  end

  defp clip(_value, _key), do: ""

  defp replace(blocks, filled),
    do: Enum.map(blocks, &if(&1["id"] == filled["id"], do: filled, else: &1))

  defp swap(blocks, from, to) do
    left = Enum.at(blocks, from)
    right = Enum.at(blocks, to)

    blocks
    |> List.replace_at(from, right)
    |> List.replace_at(to, left)
  end
end
