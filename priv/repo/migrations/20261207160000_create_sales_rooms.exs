defmodule Tymeslot.Repo.Migrations.CreateSalesRooms do
  use Ecto.Migration

  # excellent_migrations:safety-assured-for-this-file column_reference_added
  # excellent_migrations:safety-assured-for-this-file index_not_concurrently
  #
  # The reference and the index are created with the table. It is empty and
  # unreachable until this migration commits, so there are no existing rows
  # to validate and no concurrent readers to lock out.

  def change do
    create table(:sales_rooms) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false

      add :blocks, {:array, :map}, null: false, default: []

      timestamps(type: :utc_datetime)
    end

    create unique_index(:sales_rooms, [:profile_id])
  end
end
