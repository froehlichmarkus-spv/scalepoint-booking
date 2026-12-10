defmodule Tymeslot.SalesRooms.SalesRoomQueries do
  @moduledoc """
  Reads and writes for `sales_rooms`.
  """

  alias Tymeslot.Repo
  alias Tymeslot.SalesRooms.SalesRoomSchema

  @spec get_by_profile(integer()) :: SalesRoomSchema.t() | nil
  def get_by_profile(profile_id) when is_integer(profile_id) do
    Repo.get_by(SalesRoomSchema, profile_id: profile_id)
  end

  @spec get(integer()) :: SalesRoomSchema.t() | nil
  def get(id) when is_integer(id), do: Repo.get(SalesRoomSchema, id)

  @spec insert(Ecto.Changeset.t()) :: {:ok, SalesRoomSchema.t()} | {:error, Ecto.Changeset.t()}
  def insert(changeset), do: Repo.insert(changeset)

  @spec update(Ecto.Changeset.t()) :: {:ok, SalesRoomSchema.t()} | {:error, Ecto.Changeset.t()}
  def update(changeset), do: Repo.update(changeset)
end
