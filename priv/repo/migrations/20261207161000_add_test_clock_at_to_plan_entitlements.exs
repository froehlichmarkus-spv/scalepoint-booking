defmodule Tymeslot.Repo.Migrations.AddTestClockAtToPlanEntitlements do
  use Ecto.Migration

  def change do
    alter table(:plan_entitlements) do
      # Nullable, no default: a metadata-only add. Written only while
      # GROWTH_OS_BILLING_TEST_CLOCK is on. Production leaves it null and
      # never compares grace against it.
      add(:test_clock_at, :utc_datetime)
    end
  end
end
