defmodule TymeslotWeb.Themes.Shared.Components.SalesRoom do
  @moduledoc """
  The blocks a visitor reads beside the calendar. Copy comes from the host.
  A video frame uses only the embed address the allowlist built.
  """

  use Phoenix.Component
  use Gettext, backend: TymeslotWeb.Gettext

  alias Tymeslot.Profiles
  alias Tymeslot.Profiles.Avatars.Fallback
  alias TymeslotWeb.Gettext, as: WebGettext
  alias TymeslotWeb.Helpers.LocaleFormat
  alias TymeslotWeb.Themes.Shared.LocalizationHelpers

  import TymeslotWeb.Components.CoreComponents.Icons, only: [icon: 1]

  attr :room, :map, required: true
  attr :profile, :map, default: nil

  @spec story(map()) :: Phoenix.LiveView.Rendered.t()
  def story(assigns) do
    blocks = Enum.map(assigns.room.blocks, &localise/1)

    assigns =
      assigns
      |> assign(:room, %{assigns.room | blocks: blocks})
      |> assign(host: host(assigns.profile), cta: cta_label(blocks))

    ~H"""
    <div id="sales-room" class="sales-room__story">
      <%= for block <- @room.blocks, block["type"] == "hero" do %>
        {block_markup(block, @room.id, %{host: @host, cta: @cta})}
      <% end %>
      <div class="sales-room__rest">
        <%= for block <- @room.blocks, block["type"] != "hero" do %>
          {block_markup(block, @room.id, %{host: @host, cta: @cta})}
        <% end %>
      </div>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :id, :string, required: true
  slot :inner_block, required: true

  defp section(assigns) do
    ~H"""
    <section class="sales-room__section" id={@id} aria-labelledby={"#{@id}-title"}>
      <h2 class="sales-room__section-title" id={"#{@id}-title"}>{@title}</h2>
      {render_slot(@inner_block)}
    </section>
    """
  end

  defp block_markup(%{"type" => "hero"} = block, _room_id, meta) do
    assigns = %{
      block: block,
      host: meta.host,
      cta: meta.cta,
      month: demo_month(),
      weekdays: LocalizationHelpers.weekday_headings(:monday),
      days: demo_days(),
      times: demo_times()
    }

    ~H"""
    <header class="sales-room__hero">
      <div class="aur aur-booking" aria-hidden="true">
        <i class="a1"></i><i class="a2"></i><i class="a3"></i><i class="a4"></i>
      </div>
      <div class="sales-room__hero-grid">
        <div class="sales-room__copy">
          <div :if={@host} class="sales-room__host">
            <span class="sales-room__initials" aria-hidden="true">{@host.initials}</span>
            <p class="sales-room__host-name">{@host.name}</p>
          </div>
          <h1 class="sales-room__title">{@block["headline"]}</h1>
          <p :if={@block["subline"] != ""} class="sales-room__subline">{@block["subline"]}</p>
          <a :if={@cta} class="sales-room__cta" href="#sales-room-book">{@cta}</a>
        </div>
        <figure class="sales-room__stage">
          <div class="sales-room__photo">
            <img
              :if={image?(@block["image"])}
              src={src(@block["image"]["path"])}
              alt={@block["image"]["alt"]}
            />
            <img
              :if={!image?(@block["image"])}
              src="/images/marketing/booking-hero.jpg"
              alt={dgettext("booking", "Demo data")}
            />
            <p class="sales-room__cap">{dgettext("booking", "Demo data")}</p>
          </div>
          <article class="sales-room__float sales-room__float--calendar" aria-hidden="true">
            <div class="folio-calendar">
              <div class="folio-calendar__header">
                <span class="folio-calendar__nav">
                  <.icon name="hero-chevron-left-mini" class="folio-calendar__nav-icon" />
                </span>
                <p class="folio-calendar__month">{@month}</p>
                <span class="folio-calendar__nav">
                  <.icon name="hero-chevron-right-mini" class="folio-calendar__nav-icon" />
                </span>
              </div>
              <div class="folio-calendar__weekdays">
                <span :for={day <- @weekdays} class="folio-calendar__weekday">{day}</span>
              </div>
              <div class="folio-calendar__grid">
                <span :for={day <- @days} class={day.class}>
                  <span class="calendar-day__number">{day.number}</span>
                </span>
              </div>
            </div>
          </article>
          <article class="sales-room__float sales-room__float--times" aria-hidden="true">
            <div class="folio-calendar sales-room__demo-times">
              <p class="slot-list__heading">{@times.heading}</p>
              <div class="slot-list__period">
                <p class="slot-list__period-label">{@times.morning}</p>
                <div class="sales-room__demo-grid">
                  <span :for={time <- @times.morning_times} class="slot-list__slot">{time}</span>
                </div>
              </div>
              <div class="slot-list__period">
                <p class="slot-list__period-label">{@times.afternoon}</p>
                <div class="sales-room__demo-grid">
                  <span :for={time <- @times.afternoon_times} class="slot-list__slot">{time}</span>
                </div>
              </div>
            </div>
          </article>
        </figure>
      </div>
    </header>
    """
  end

  defp block_markup(%{"type" => "offer"} = block, _room_id, _meta) do
    assigns = %{block: block}

    ~H"""
    <.section id="sales-room-offer" title={dgettext("booking", "What is included")}>
      <ol class="sales-room__points">
        <li :for={{point, index} <- Enum.with_index(@block["points"], 1)}>
          <span class="sales-room__index" aria-hidden="true">{index}</span>
          <span>{point}</span>
        </li>
      </ol>
    </.section>
    """
  end

  defp block_markup(%{"type" => "gallery"} = block, _room_id, _meta) do
    assigns = %{block: block}

    ~H"""
    <.section id="sales-room-gallery" title={dgettext("booking", "A look at the work")}>
      <ul class="sales-room__gallery">
        <li :for={image <- @block["images"]}>
          <figure>
            <img src={src(image["path"])} alt="" />
            <figcaption>{image["alt"]}</figcaption>
          </figure>
        </li>
      </ul>
    </.section>
    """
  end

  defp block_markup(%{"type" => "video"} = block, _room_id, _meta) do
    assigns = %{block: block}

    ~H"""
    <.section id="sales-room-video" title={dgettext("booking", "Video")}>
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
    </.section>
    """
  end

  defp block_markup(%{"type" => "brochure"} = block, room_id, _meta) do
    assigns = %{block: block, room_id: room_id}

    ~H"""
    <.section id="sales-room-documents" title={dgettext("booking", "Documents")}>
      <ul class="sales-room__brochures">
        <li :for={file <- @block["files"]}>
          <a href={"/downloads/sales-room/#{@room_id}/#{file["id"]}"}>
            <span>{file["name"]}</span>
            <span class="sales-room__download">{dgettext("booking", "Download")}</span>
          </a>
        </li>
      </ul>
    </.section>
    """
  end

  defp block_markup(%{"type" => "testimonials"} = block, _room_id, _meta) do
    assigns = %{block: block}

    ~H"""
    <.section id="sales-room-quotes" title={dgettext("booking", "In their words")}>
      <ul class="sales-room__quotes">
        <li :for={item <- @block["items"]}>
          <blockquote>
            <p>{item["quote"]}</p>
            <footer>{item["name"]}</footer>
          </blockquote>
        </li>
      </ul>
    </.section>
    """
  end

  defp block_markup(%{"type" => "logos"} = block, _room_id, _meta) do
    assigns = %{block: block}

    ~H"""
    <.section id="sales-room-logos" title={dgettext("booking", "Worked with")}>
      <ul class="sales-room__logos">
        <li :for={image <- @block["images"]}>
          <img src={src(image["path"])} alt={image["alt"]} />
        </li>
      </ul>
    </.section>
    """
  end

  defp block_markup(%{"type" => "faq"} = block, _room_id, _meta) do
    assigns = %{block: block}

    ~H"""
    <.section id="sales-room-faq" title={dgettext("booking", "Questions")}>
      <div class="sales-room__faq">
        <details :for={item <- @block["items"]}>
          <summary>
            <span>{item["question"]}</span>
            <.icon name="hero-chevron-down" class="sales-room__chevron" />
          </summary>
          <p>{item["answer"]}</p>
        </details>
      </div>
    </.section>
    """
  end

  defp block_markup(%{"type" => "cta"} = block, _room_id, _meta) do
    assigns = %{block: block}

    ~H"""
    <p class="sales-room__close">
      <a class="sales-room__cta" href="#sales-room-book">{@block["label"]}</a>
    </p>
    """
  end

  defp block_markup(_block, _room_id, _meta), do: nil

  defp host(nil), do: nil

  defp host(profile) do
    name = Profiles.display_name(profile)

    if is_binary(name) and String.trim(name) != "" do
      %{name: name, initials: Fallback.initials(profile)}
    end
  end

  defp localise(block) do
    locale = Gettext.get_locale(WebGettext)

    case get_in(block, ["i18n", locale]) do
      %{} = texts ->
        block
        |> put_localised_fields(texts)
        |> put_localised_images(texts["images"])

      _missing ->
        block
    end
  end

  defp put_localised_fields(block, texts) do
    Enum.reduce(texts, block, fn
      {"points", points}, acc when is_list(points) -> Map.put(acc, "points", points)
      {"items", items}, acc when is_list(items) -> Map.put(acc, "items", items)
      {key, value}, acc when is_binary(value) and value != "" -> Map.put(acc, key, value)
      _other, acc -> acc
    end)
  end

  defp put_localised_images(block, images) when is_list(images) do
    Map.update(block, "images", [], fn current ->
      current
      |> Enum.with_index()
      |> Enum.map(fn {image, index} -> overlay_image(image, Enum.at(images, index)) end)
    end)
  end

  defp put_localised_images(block, _images), do: block

  defp overlay_image(image, %{"alt" => alt} = copy) when is_binary(alt) and alt != "" do
    image = Map.put(image, "alt", alt)

    case copy["path"] do
      path when is_binary(path) and path != "" -> Map.put(image, "path", path)
      _other -> image
    end
  end

  defp overlay_image(image, _copy), do: image

  # A still of the live December calendar: Monday first, today marked, the
  # next day chosen. It is drawn, not photographed, so the type stays the
  # page's own size.
  defp demo_month do
    locale = Gettext.get_locale(WebGettext)
    "#{LocaleFormat.format_standalone_month_name(12, locale)} 2026"
  end

  defp demo_days do
    start = Date.beginning_of_week(~D[2026-12-01], :monday)
    finish = Date.end_of_week(~D[2026-12-31], :monday)

    Enum.map(Date.range(start, finish), fn date ->
      current = date.month == 12

      %{
        number: date.day,
        class: [
          "calendar-day",
          current && date.day > 10 && "calendar-day--available",
          date == ~D[2026-12-11] && "calendar-day--selected",
          not current && "calendar-day--other-month",
          date == ~D[2026-12-10] && "calendar-day--today"
        ]
      }
    end)
  end

  defp demo_times do
    german = Gettext.get_locale(WebGettext) == "de"

    %{
      heading: dpgettext("booking_voice", "folio", "Available times"),
      morning: dgettext("datetime", "Morning"),
      afternoon: dgettext("datetime", "Afternoon"),
      morning_times:
        if(german,
          do: ["08:00", "08:45", "09:30", "10:15"],
          else: ["8:00 AM", "8:45 AM", "9:30 AM", "10:15 AM"]
        ),
      afternoon_times:
        if(german,
          do: ["11:00", "11:45", "12:30", "13:15"],
          else: ["11:00 AM", "11:45 AM", "12:30 PM", "1:15 PM"]
        )
    }
  end

  defp cta_label(blocks) do
    Enum.find_value(blocks, fn
      %{"type" => "cta", "label" => label} when is_binary(label) and label != "" -> label
      _other -> nil
    end)
  end

  defp image?(nil), do: false

  defp image?(%{"path" => path, "alt" => alt}) when is_binary(path) and is_binary(alt),
    do: path != "" and alt != ""

  defp image?(_other), do: false

  defp src(path), do: "/uploads/" <> path
end
