defmodule Tymeslot.SalesRooms.SalesRoomSchema do
  @moduledoc """
  One sales room for a booking profile. The blocks stay stored when a plan
  change hides them from the public page.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Tymeslot.Profiles.ProfileSchema

  @type t :: %__MODULE__{
          id: integer() | nil,
          profile_id: integer() | nil,
          blocks: [map()],
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "sales_rooms" do
    belongs_to :profile, ProfileSchema

    field :blocks, {:array, :map}, default: []

    timestamps(type: :utc_datetime)
  end

  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(room, attrs) do
    room
    |> cast(attrs, [:profile_id, :blocks])
    |> validate_required([:profile_id])
    |> unique_constraint(:profile_id)
    |> foreign_key_constraint(:profile_id)
  end
end
