defmodule Tymeslot.SalesRooms do
  @moduledoc """
  The story a Pro booking page shows beside its calendar.

  Free keeps the calendar and the badge. The blocks stay stored and come
  back if the host returns to Pro. A visitor never sees a testimonial or a
  logo the host did not enter.
  """

  alias Tymeslot.Plans
  alias Tymeslot.Profiles
  alias Tymeslot.Profiles.ProfileSchema
  alias Tymeslot.SalesRooms.Blocks
  alias Tymeslot.SalesRooms.SalesRoomQueries
  alias Tymeslot.SalesRooms.SalesRoomSchema
  alias Tymeslot.SalesRooms.Storage

  @type public_room :: %{id: integer(), blocks: [map()]}

  @doc "True when this host's plan may publish a sales room."
  @spec allowed?(integer()) :: boolean()
  def allowed?(user_id) when is_integer(user_id) do
    not Plans.enabled?() or Plans.feature?(Plans.effective_plan(user_id), :sales_room_allowed)
  end

  def allowed?(_user_id), do: false

  @doc "The profile's room, creating the empty one on first use."
  @spec ensure(ProfileSchema.t()) :: {:ok, SalesRoomSchema.t()} | {:error, Ecto.Changeset.t()}
  def ensure(%ProfileSchema{id: profile_id}) when is_integer(profile_id) do
    case SalesRoomQueries.get_by_profile(profile_id) do
      %SalesRoomSchema{} = room ->
        {:ok, room}

      nil ->
        %SalesRoomSchema{}
        |> SalesRoomSchema.changeset(%{profile_id: profile_id, blocks: Blocks.defaults()})
        |> SalesRoomQueries.insert()
    end
  end

  @doc "The blocks a visitor may see, or nil when the plan or the content hides them."
  @spec public_for(ProfileSchema.t() | nil, integer() | nil) :: public_room() | nil
  def public_for(%ProfileSchema{id: profile_id}, user_id) when is_integer(user_id) do
    if allowed?(user_id) do
      publish(SalesRoomQueries.get_by_profile(profile_id))
    end
  end

  def public_for(_profile, _user_id), do: nil

  @doc "Replaces the stored blocks when the plan allows a change."
  @spec save(ProfileSchema.t(), [map()]) ::
          {:ok, SalesRoomSchema.t()} | {:error, :pro_required | Ecto.Changeset.t()}
  def save(%ProfileSchema{user_id: user_id} = profile, blocks) when is_list(blocks) do
    if allowed?(user_id) do
      with {:ok, room} <- ensure(profile) do
        room
        |> SalesRoomSchema.changeset(%{blocks: Blocks.normalize(blocks)})
        |> SalesRoomQueries.update()
      end
    else
      {:error, :pro_required}
    end
  end

  @doc "Stores an image on the gallery or the logo row."
  @spec attach_image(ProfileSchema.t(), String.t(), Path.t(), String.t()) ::
          {:ok, SalesRoomSchema.t()} | {:error, atom() | Ecto.Changeset.t()}
  def attach_image(%ProfileSchema{} = profile, type, source, alt)
      when type in ["gallery", "logos"] do
    with :ok <- permit(profile),
         {:ok, room} <- ensure(profile),
         {:ok, path} <- Storage.store_image(profile.id, source),
         {:ok, blocks} <- Blocks.add_image(room.blocks, type, path, alt) do
      save(profile, blocks)
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Stores a brochure PDF."
  @spec attach_brochure(ProfileSchema.t(), Path.t(), String.t()) ::
          {:ok, SalesRoomSchema.t()} | {:error, atom() | Ecto.Changeset.t()}
  def attach_brochure(%ProfileSchema{} = profile, source, name) do
    with :ok <- permit(profile),
         {:ok, room} <- ensure(profile),
         {:ok, path} <- Storage.store_pdf(profile.id, source),
         {:ok, blocks} <- Blocks.add_brochure(room.blocks, path, name) do
      save(profile, blocks)
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "A brochure a visitor of a published room may download."
  @spec public_file(integer(), String.t()) :: {:ok, Path.t(), String.t()} | :error
  def public_file(room_id, file_id) when is_integer(room_id) and is_binary(file_id) do
    case SalesRoomQueries.get(room_id) do
      %SalesRoomSchema{} = room -> published_file(room, file_id)
      nil -> :error
    end
  end

  def public_file(_room_id, _file_id), do: :error

  defp publish(nil), do: nil

  defp publish(%SalesRoomSchema{} = room) do
    case Blocks.presentable(room.blocks) do
      [] -> nil
      blocks -> %{id: room.id, blocks: blocks}
    end
  end

  defp published_file(room, file_id) do
    profile = room_profile(room)

    with true <- profile != nil and allowed?(profile.user_id),
         path when is_binary(path) <- Blocks.brochure_path(room.blocks, file_id),
         {:ok, absolute} <- Storage.resolve_pdf(room.profile_id, path) do
      name =
        room.blocks
        |> Blocks.presentable()
        |> Enum.find_value("document.pdf", fn block ->
          block["type"] == "brochure" &&
            Enum.find_value(block["files"], &if(&1["id"] == file_id, do: &1["name"]))
        end)

      {:ok, absolute, name}
    else
      _other -> :error
    end
  end

  defp room_profile(%SalesRoomSchema{profile_id: profile_id}) do
    Profiles.get_profile_by_id(profile_id)
  end

  defp permit(%ProfileSchema{user_id: user_id}) do
    if allowed?(user_id), do: :ok, else: {:error, :pro_required}
  end
end
