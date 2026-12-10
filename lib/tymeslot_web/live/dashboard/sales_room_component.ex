defmodule TymeslotWeb.Dashboard.SalesRoomComponent do
  @moduledoc """
  Dashboard editor for the blocks beside the booking calendar.

  A Free host can read the blocks and is told that Pro publishes them. The
  public page hides them without deleting what was saved on Pro.
  """

  use TymeslotWeb, :live_component
  use Gettext, backend: TymeslotWeb.Gettext

  alias Tymeslot.Media.Uploads
  alias Tymeslot.Profiles.ProfileSchema
  alias Tymeslot.SalesRooms
  alias Tymeslot.SalesRooms.Blocks
  alias Tymeslot.SalesRooms.Storage
  alias TymeslotWeb.Helpers.UploadHandler
  alias TymeslotWeb.Live.Shared.Flash

  @impl Phoenix.LiveComponent
  def update(assigns, socket) do
    socket =
      socket
      |> assign(assigns)
      |> assign_new(:selected, fn -> "hero" end)
      |> assign_new(:alt, fn -> "" end)
      |> assign_new(:brochure_name, fn -> "" end)
      |> assign_new(:error, fn -> nil end)
      |> load_room()
      |> allow_files()

    {:ok, socket}
  end

  @impl Phoenix.LiveComponent
  def handle_event("select", %{"id" => id}, socket) do
    {:noreply, assign(socket, :selected, id)}
  end

  def handle_event("move", %{"id" => id, "dir" => dir}, socket) do
    {:noreply, write(socket, Blocks.move(socket.assigns.room.blocks, id, dir))}
  end

  def handle_event("toggle", %{"id" => id}, socket) do
    {:noreply, write(socket, Blocks.toggle(socket.assigns.room.blocks, id))}
  end

  def handle_event("save_block", %{"block_id" => id, "block" => params}, socket) do
    case Blocks.put_text(socket.assigns.room.blocks, id, params) do
      {:ok, blocks} ->
        {:noreply, write(socket, blocks)}

      {:error, :video} ->
        {:noreply,
         refuse(socket, dgettext("dashboard_booking_pages", "That video link is not supported."))}

      {:error, :unknown} ->
        {:noreply, socket}
    end
  end

  def handle_event("save_block", _params, socket), do: {:noreply, socket}

  def handle_event("validate_upload", params, socket) do
    socket =
      socket
      |> maybe_assign(:alt, params, "alt")
      |> maybe_assign(:brochure_name, params, "name")

    {:noreply, socket}
  end

  def handle_event("add_gallery", %{"alt" => alt}, socket) do
    {:noreply,
     take_upload(socket, :gallery, alt, &SalesRooms.attach_image(&1, "gallery", &2, alt))}
  end

  def handle_event("add_logo", %{"alt" => alt}, socket) do
    {:noreply, take_upload(socket, :logo, alt, &SalesRooms.attach_image(&1, "logos", &2, alt))}
  end

  def handle_event("add_brochure", %{"name" => name}, socket) do
    {:noreply, take_upload(socket, :brochure, name, &SalesRooms.attach_brochure(&1, &2, name))}
  end

  def handle_event("remove_media", %{"type" => type, "id" => id}, socket) do
    {:noreply, write(socket, Blocks.remove_media(socket.assigns.room.blocks, type, id))}
  end

  attr :block, :map, required: true
  attr :allowed, :boolean, required: true
  attr :alt, :string, required: true
  attr :brochure_name, :string, required: true
  attr :uploads, :map, required: true
  attr :myself, :any, required: true

  defp editor(assigns) do
    ~H"""
    <form
      id={"sales-room-form-#{@block["id"]}"}
      phx-submit="save_block"
      phx-target={@myself}
      novalidate
      class="sales-room-editor__form"
    >
      <input type="hidden" name="block_id" value={@block["id"]} />
      {fields(@block, @allowed)}
      <button type="submit" class="gos-btn gos-btn--primary" disabled={not @allowed}>
        {dgettext("dashboard_booking_pages", "Save")}
      </button>
    </form>
    <.upload_fields
      :if={@block["type"] in ["gallery", "logos", "brochure"]}
      block={@block}
      allowed={@allowed}
      alt={@alt}
      brochure_name={@brochure_name}
      uploads={@uploads}
      myself={@myself}
    />
    """
  end

  defp fields(%{"type" => "hero"} = block, allowed) do
    assigns = %{block: block, allowed: allowed}

    ~H"""
    <.input
      type="text"
      name="block[headline]"
      value={@block["headline"]}
      label={dgettext("dashboard_booking_pages", "Headline")}
      maxlength="120"
      disabled={not @allowed}
    />
    <.input
      type="textarea"
      name="block[subline]"
      value={@block["subline"]}
      label={dgettext("dashboard_booking_pages", "Supporting line")}
      maxlength="280"
      rows={3}
      class="sales-room-editor__subline"
      disabled={not @allowed}
    />
    """
  end

  defp fields(%{"type" => "offer"} = block, allowed) do
    assigns = %{block: block, allowed: allowed}

    ~H"""
    <.input
      type="textarea"
      name="block[points]"
      value={Enum.join(@block["points"], "\n")}
      label={dgettext("dashboard_booking_pages", "Points, one per line")}
      rows={5}
      disabled={not @allowed}
    />
    """
  end

  defp fields(%{"type" => "video"} = block, allowed) do
    assigns = %{block: block, allowed: allowed}

    ~H"""
    <.input
      type="url"
      name="block[url]"
      value={@block["url"]}
      label={dgettext("dashboard_booking_pages", "Video link")}
      disabled={not @allowed}
    />
    <p class="gos-help">
      {dgettext("dashboard_booking_pages", "Paste a YouTube, Vimeo or Loom link.")}
    </p>
    """
  end

  defp fields(%{"type" => "cta"} = block, allowed) do
    assigns = %{block: block, allowed: allowed}

    ~H"""
    <.input
      type="text"
      name="block[label]"
      value={@block["label"]}
      label={dgettext("dashboard_booking_pages", "Button label")}
      maxlength="40"
      disabled={not @allowed}
    />
    <p class="gos-help">
      {dgettext("dashboard_booking_pages", "The button scrolls to the calendar.")}
    </p>
    """
  end

  defp fields(%{"type" => "testimonials"} = block, allowed) do
    assigns = %{rows: editor_rows(block), allowed: allowed}

    ~H"""
    <div :for={{row, index} <- Enum.with_index(@rows)} class="sales-room-editor__pair">
      <.input
        type="text"
        name={"block[items][#{index}][quote]"}
        value={row["quote"]}
        label={dgettext("dashboard_booking_pages", "Quote")}
        maxlength="400"
        disabled={not @allowed}
      />
      <.input
        type="text"
        name={"block[items][#{index}][name]"}
        value={row["name"]}
        label={dgettext("dashboard_booking_pages", "Name")}
        maxlength="80"
        disabled={not @allowed}
      />
    </div>
    """
  end

  defp fields(%{"type" => "faq"} = block, allowed) do
    assigns = %{rows: editor_rows(block), allowed: allowed}

    ~H"""
    <div :for={{row, index} <- Enum.with_index(@rows)} class="sales-room-editor__pair">
      <.input
        type="text"
        name={"block[items][#{index}][question]"}
        value={row["question"]}
        label={dgettext("dashboard_booking_pages", "Question")}
        maxlength="160"
        disabled={not @allowed}
      />
      <.input
        type="textarea"
        name={"block[items][#{index}][answer]"}
        value={row["answer"]}
        label={dgettext("dashboard_booking_pages", "Answer")}
        maxlength="600"
        disabled={not @allowed}
      />
    </div>
    """
  end

  defp fields(_block, _allowed), do: nil

  attr :block, :map, required: true
  attr :allowed, :boolean, required: true
  attr :alt, :string, required: true
  attr :brochure_name, :string, required: true
  attr :uploads, :map, required: true
  attr :myself, :any, required: true

  defp upload_fields(%{"block" => %{"type" => "brochure"}} = assigns) do
    ~H"""
    <ul class="sales-room-editor__files">
      <li :for={file <- @block["files"]}>
        <span>{file["name"]}</span>
        <button
          type="button"
          class="gos-btn gos-btn--ghost"
          phx-click="remove_media"
          phx-value-type="brochure"
          phx-value-id={file["id"]}
          phx-target={@myself}
          disabled={not @allowed}
        >
          {dgettext("dashboard_booking_pages", "Remove")}
        </button>
      </li>
    </ul>
    <form
      id="sales-room-brochure"
      phx-submit="add_brochure"
      phx-change="validate_upload"
      phx-target={@myself}
      novalidate
    >
      <.input
        type="text"
        name="name"
        value={@brochure_name}
        label={dgettext("dashboard_booking_pages", "Brochure name")}
        maxlength="120"
        disabled={not @allowed}
      />
      <.live_file_input upload={@uploads.brochure} />
      <p class="gos-help">{dgettext("dashboard_booking_pages", "PDF files up to 20 MB.")}</p>
      <button type="submit" class="gos-btn gos-btn--secondary" disabled={not @allowed}>
        {dgettext("dashboard_booking_pages", "Add brochure")}
      </button>
    </form>
    """
  end

  defp upload_fields(assigns) do
    type = assigns.block["type"]
    event = if type == "logos", do: "add_logo", else: "add_gallery"
    upload = if type == "logos", do: assigns.uploads.logo, else: assigns.uploads.gallery
    assigns = assign(assigns, event: event, upload: upload, kind: type)

    ~H"""
    <ul class="sales-room-editor__files">
      <li :for={image <- @block["images"]}>
        <span>{image["alt"]}</span>
        <button
          type="button"
          class="gos-btn gos-btn--ghost"
          phx-click="remove_media"
          phx-value-type={@kind}
          phx-value-id={image["id"]}
          phx-target={@myself}
          disabled={not @allowed}
        >
          {dgettext("dashboard_booking_pages", "Remove")}
        </button>
      </li>
    </ul>
    <form
      id={"sales-room-#{@kind}"}
      phx-submit={@event}
      phx-change="validate_upload"
      phx-target={@myself}
      novalidate
    >
      <.input
        type="text"
        name="alt"
        value={@alt}
        label={dgettext("dashboard_booking_pages", "Description")}
        maxlength="160"
        disabled={not @allowed}
      />
      <.live_file_input upload={@upload} />
      <button type="submit" class="gos-btn gos-btn--secondary" disabled={not @allowed}>
        {if @kind == "logos",
          do: dgettext("dashboard_booking_pages", "Add a logo"),
          else: dgettext("dashboard_booking_pages", "Add image")}
      </button>
    </form>
    """
  end

  @impl Phoenix.LiveComponent
  def render(assigns) do
    block =
      Enum.find(assigns.room.blocks, &(&1["id"] == assigns.selected)) || hd(assigns.room.blocks)

    assigns = assign(assigns, :block, block)

    ~H"""
    <div id={@id} class="sales-room-editor">
      <.dashboard_page icon="hero-photo" title={dgettext("dashboard_common", "Sales room")}>
        <p class="gos-lead">
          {dgettext(
            "dashboard_booking_pages",
            "Show a short story beside the calendar. A Free page keeps the calendar and the badge."
          )}
        </p>

        <p :if={not @allowed} id="sales-room-upgrade" class="gos-plan-notice" role="status">
          {dgettext(
            "dashboard_booking_pages",
            "These blocks stay on your account. Pro publishes them beside the calendar."
          )}
        </p>
        <p :if={@error} class="gos-msg" role="alert">{@error}</p>

        <div class="sales-room-editor__layout">
          <ol class="sales-room-editor__order">
            <li
              :for={item <- @room.blocks}
              id={"sales-room-block-#{item["id"]}"}
              data-block-id={item["id"]}
              class="sales-room-editor__row"
            >
              <span class="sales-room-editor__grip" aria-hidden="true">
                <.icon name="hero-bars-3" class="gos-icon" />
              </span>
              <button
                type="button"
                class="sales-room-editor__name"
                phx-click="select"
                phx-value-id={item["id"]}
                phx-target={@myself}
                aria-current={if item["id"] == @block["id"], do: "true"}
              >
                {type_label(item["type"])}
              </button>
              <.tooltip text={dgettext("dashboard_booking_pages", "Move up")}>
                <button
                  type="button"
                  id={"sales-room-up-#{item["id"]}"}
                  class="gos-iconbtn"
                  phx-click="move"
                  phx-value-id={item["id"]}
                  phx-value-dir="up"
                  phx-target={@myself}
                  disabled={not @allowed}
                  aria-label={dgettext("dashboard_booking_pages", "Move up")}
                >
                  <.icon name="hero-chevron-up-mini" class="gos-icon" />
                </button>
              </.tooltip>
              <.tooltip text={dgettext("dashboard_booking_pages", "Move down")}>
                <button
                  type="button"
                  id={"sales-room-down-#{item["id"]}"}
                  class="gos-iconbtn"
                  phx-click="move"
                  phx-value-id={item["id"]}
                  phx-value-dir="down"
                  phx-target={@myself}
                  disabled={not @allowed}
                  aria-label={dgettext("dashboard_booking_pages", "Move down")}
                >
                  <.icon name="hero-chevron-down-mini" class="gos-icon" />
                </button>
              </.tooltip>
              <button
                type="button"
                id={"sales-room-shown-#{item["id"]}"}
                class="sales-room-editor__switch"
                role="switch"
                aria-checked={to_string(item["enabled"] == true)}
                phx-click="toggle"
                phx-value-id={item["id"]}
                phx-target={@myself}
                disabled={not @allowed}
                aria-label={
                  if item["enabled"],
                    do: dgettext("dashboard_booking_pages", "Shown"),
                    else: dgettext("dashboard_booking_pages", "Hidden")
                }
              >
                <span></span>
              </button>
            </li>
          </ol>

          <div class="gos-card">
            <h2 class="gos-h3">{type_label(@block["type"])}</h2>
            <.editor
              block={@block}
              allowed={@allowed}
              alt={@alt}
              brochure_name={@brochure_name}
              uploads={@uploads}
              myself={@myself}
            />
          </div>
        </div>
      </.dashboard_page>
    </div>
    """
  end

  defp load_room(socket) do
    %ProfileSchema{} = profile = socket.assigns.profile

    case SalesRooms.ensure(profile) do
      {:ok, room} ->
        socket
        |> assign(:room, %{room | blocks: Blocks.normalize(room.blocks)})
        |> assign(:allowed, SalesRooms.allowed?(profile.user_id))

      {:error, _changeset} ->
        socket
        |> assign(:room, %{blocks: Blocks.defaults(), id: nil, profile_id: profile.id})
        |> assign(:allowed, false)
    end
  end

  defp allow_files(socket) do
    if socket.assigns[:uploads] && socket.assigns.uploads[:gallery] do
      socket
    else
      socket
      |> allow_upload(
        :gallery,
        upload_opts(Uploads.allowed_extensions(:image), Storage.image_limit())
      )
      |> allow_upload(
        :logo,
        upload_opts(Uploads.allowed_extensions(:image), Storage.image_limit())
      )
      |> allow_upload(:brochure, upload_opts([".pdf"], Storage.pdf_limit()))
    end
  end

  defp upload_opts(extensions, limit) do
    [
      accept: extensions,
      max_entries: 1,
      max_file_size: limit,
      auto_upload: true
    ]
  end

  defp write(socket, blocks) do
    case SalesRooms.save(socket.assigns.profile, blocks) do
      {:ok, room} ->
        socket
        |> assign(:room, %{room | blocks: Blocks.normalize(room.blocks)})
        |> assign(:error, nil)
        |> Flash.put_flash(:info, dgettext("dashboard_booking_pages", "Saved."))

      {:error, :pro_required} ->
        refuse(socket, dgettext("dashboard_booking_pages", "Pro is required to publish changes."))

      {:error, _changeset} ->
        refuse(socket, dgettext("dashboard_booking_pages", "Pro is required to publish changes."))
    end
  end

  defp take_upload(socket, key, label, store) do
    if String.trim(label) == "" do
      refuse(socket, dgettext("dashboard_booking_pages", "Describe the file before adding it."))
    else
      case UploadHandler.settle_upload(socket, key) do
        {socket, :in_progress} ->
          socket

        {socket, :settled} ->
          consume_upload(socket, key, store)
      end
    end
  end

  defp consume_upload(socket, key, store) do
    profile = socket.assigns.profile

    results =
      consume_uploaded_entries(socket, key, fn %{path: path}, _entry ->
        {:ok, store.(profile, path)}
      end)

    case results do
      [{:ok, room}] ->
        socket
        |> assign(:room, %{room | blocks: Blocks.normalize(room.blocks)})
        |> assign(:error, nil)
        |> assign(:alt, "")
        |> assign(:brochure_name, "")
        |> Flash.put_flash(:info, dgettext("dashboard_booking_pages", "Saved."))

      [{:error, :too_large}] ->
        refuse(socket, dgettext("dashboard_booking_pages", "The file is too large."))

      [{:error, :unsafe_pdf}] ->
        refuse(socket, dgettext("dashboard_booking_pages", "That file is not a PDF we can use."))

      [{:error, :invalid_pdf}] ->
        refuse(socket, dgettext("dashboard_booking_pages", "That file is not a PDF we can use."))

      [{:error, :invalid_image}] ->
        refuse(
          socket,
          dgettext("dashboard_booking_pages", "That file is not an image we can use.")
        )

      [{:error, :pro_required}] ->
        refuse(socket, dgettext("dashboard_booking_pages", "Pro is required to publish changes."))

      [] ->
        refuse(socket, dgettext("dashboard_booking_pages", "Choose a file first."))

      _other ->
        refuse(
          socket,
          dgettext("dashboard_booking_pages", "That file is not an image we can use.")
        )
    end
  end

  defp refuse(socket, message), do: assign(socket, :error, message)

  defp maybe_assign(socket, key, params, param) do
    if Map.has_key?(params, param), do: assign(socket, key, params[param] || ""), else: socket
  end

  defp editor_rows(%{"type" => "testimonials", "items" => []}),
    do: [%{"quote" => "", "name" => ""}]

  defp editor_rows(%{"type" => "faq", "items" => []}), do: [%{"question" => "", "answer" => ""}]
  defp editor_rows(%{"items" => items}), do: items

  defp type_label("hero"), do: dgettext("dashboard_booking_pages", "Hero")
  defp type_label("offer"), do: dgettext("dashboard_booking_pages", "Offer")
  defp type_label("gallery"), do: dgettext("dashboard_booking_pages", "Gallery")
  defp type_label("video"), do: dgettext("dashboard_booking_pages", "Video")
  defp type_label("brochure"), do: dgettext("dashboard_booking_pages", "Brochure")
  defp type_label("testimonials"), do: dgettext("dashboard_booking_pages", "Testimonials")
  defp type_label("logos"), do: dgettext("dashboard_booking_pages", "Logos")
  defp type_label("faq"), do: dgettext("dashboard_booking_pages", "Questions")
  defp type_label("cta"), do: dgettext("dashboard_booking_pages", "Closing button")
  defp type_label(_type), do: ""
end
