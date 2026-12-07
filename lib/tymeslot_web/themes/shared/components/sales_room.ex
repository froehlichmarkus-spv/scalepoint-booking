defmodule TymeslotWeb.Themes.Shared.Components.SalesRoom do
  @moduledoc """
  The blocks a visitor reads beside the calendar. Copy comes from the host.
  A video frame uses only the embed address the allowlist built.
  """

  use Phoenix.Component
  use Gettext, backend: TymeslotWeb.Gettext

  attr :room, :map, required: true

  @spec story(map()) :: Phoenix.LiveView.Rendered.t()
  def story(assigns) do
    ~H"""
    <section id="sales-room" class="sales-room__story">
      <%= for block <- @room.blocks do %>
        {block_markup(block, @room.id)}
      <% end %>
    </section>
    """
  end

  defp block_markup(%{"type" => "hero"} = block, _room_id) do
    assigns = %{block: block}

    ~H"""
    <header class="sales-room__hero">
      <img
        :if={image?(@block["image"])}
        src={src(@block["image"]["path"])}
        alt={@block["image"]["alt"]}
      />
      <h2>{@block["headline"]}</h2>
      <p :if={@block["subline"] != ""}>{@block["subline"]}</p>
    </header>
    """
  end

  defp block_markup(%{"type" => "offer"} = block, _room_id) do
    assigns = %{block: block}

    ~H"""
    <ul class="sales-room__offer">
      <li :for={point <- @block["points"]}>{point}</li>
    </ul>
    """
  end

  defp block_markup(%{"type" => "gallery"} = block, _room_id) do
    assigns = %{block: block}

    ~H"""
    <ul class="sales-room__gallery">
      <li :for={image <- @block["images"]}>
        <img src={src(image["path"])} alt={image["alt"]} />
      </li>
    </ul>
    """
  end

  defp block_markup(%{"type" => "video"} = block, _room_id) do
    assigns = %{block: block}

    ~H"""
    <div class="sales-room__video">
      <iframe
        src={@block["src"]}
        title={dgettext("booking", "Video")}
        loading="lazy"
        referrerpolicy="strict-origin-when-cross-origin"
        allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
        allowfullscreen
      ></iframe>
    </div>
    """
  end

  defp block_markup(%{"type" => "brochure"} = block, room_id) do
    assigns = %{block: block, room_id: room_id}

    ~H"""
    <ul class="sales-room__brochures">
      <li :for={file <- @block["files"]}>
        <a href={"/downloads/sales-room/#{@room_id}/#{file["id"]}"}>
          {file["name"]}
          <span>{dgettext("booking", "Download")}</span>
        </a>
      </li>
    </ul>
    """
  end

  defp block_markup(%{"type" => "testimonials"} = block, _room_id) do
    assigns = %{block: block}

    ~H"""
    <ul class="sales-room__quotes">
      <li :for={item <- @block["items"]}>
        <blockquote>
          <p>{item["quote"]}</p>
          <footer>{item["name"]}</footer>
        </blockquote>
      </li>
    </ul>
    """
  end

  defp block_markup(%{"type" => "logos"} = block, _room_id) do
    assigns = %{block: block}

    ~H"""
    <ul class="sales-room__logos">
      <li :for={image <- @block["images"]}>
        <img src={src(image["path"])} alt={image["alt"]} />
      </li>
    </ul>
    """
  end

  defp block_markup(%{"type" => "faq"} = block, _room_id) do
    assigns = %{block: block}

    ~H"""
    <div class="sales-room__faq">
      <details :for={item <- @block["items"]}>
        <summary>{item["question"]}</summary>
        <p>{item["answer"]}</p>
      </details>
    </div>
    """
  end

  defp block_markup(%{"type" => "cta"} = block, _room_id) do
    assigns = %{block: block}

    ~H"""
    <p class="sales-room__close">
      <a class="sales-room__cta" href="#sales-room-book">{@block["label"]}</a>
    </p>
    """
  end

  defp block_markup(_block, _room_id), do: nil

  defp image?(nil), do: false

  defp image?(%{"path" => path, "alt" => alt}) when is_binary(path) and is_binary(alt),
    do: path != "" and alt != ""

  defp image?(_other), do: false

  defp src(path), do: "/uploads/" <> path
end
