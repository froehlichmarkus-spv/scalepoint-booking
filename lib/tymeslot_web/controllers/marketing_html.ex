defmodule TymeslotWeb.MarketingHTML do
  @moduledoc false
  use TymeslotWeb, :html
  use Gettext, backend: TymeslotWeb.Gettext

  import TymeslotWeb.Components.LocaleSwitch

  @widths [640, 960, 1280, 1600]

  attr :base, :string, required: true
  attr :sizes, :string, required: true
  attr :width, :integer, required: true
  attr :height, :integer, required: true
  attr :alt, :string, required: true
  attr :loading, :string, default: nil
  attr :fetchpriority, :string, default: nil
  attr :style, :string, default: nil

  @spec responsive_photo(map()) :: Phoenix.LiveView.Rendered.t()
  def responsive_photo(assigns) do
    assigns = assign(assigns, :widths, @widths)

    ~H"""
    <picture>
      <source type="image/avif" sizes={@sizes} srcset={srcset(@base, "avif", @widths)} />
      <source type="image/webp" sizes={@sizes} srcset={srcset(@base, "webp", @widths)} />
      <img
        src={"/images/marketing/#{@base}.jpg"}
        width={@width}
        height={@height}
        alt={@alt}
        sizes={@sizes}
        loading={@loading}
        fetchpriority={@fetchpriority}
        decoding="async"
        style={@style}
      />
    </picture>
    """
  end

  defp srcset(base, ext, widths) do
    Enum.map_join(widths, ", ", fn width ->
      "/images/marketing/#{base}-#{width}.#{ext} #{width}w"
    end)
  end

  embed_templates "marketing_html/*"
end
