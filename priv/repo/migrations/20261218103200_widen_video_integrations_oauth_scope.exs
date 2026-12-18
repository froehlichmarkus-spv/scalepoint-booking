defmodule Tymeslot.Repo.Migrations.WidenVideoIntegrationsOauthScope do
  use Ecto.Migration

  def up do
    # Google Meet's callback stores the space-separated `scope` Google returns
    # when `include_granted_scopes=true`. Connecting Meet after Calendar (and
    # sign-in) concatenates the OIDC, Calendar and Meet grants, which runs
    # past 255 characters. `20250716105819` added `video_integrations.oauth_scope`
    # as Ecto's default `:string`, which PostgreSQL renders as varchar(255), so
    # the insert or update in
    # `Tymeslot.Integrations.Shared.OAuth.AccountMatch.create_with_race_protection/3`
    # raises `Postgrex.Error 22001` (`string_data_right_truncation`) and
    # `/auth/google/video/callback` returns 500.
    #
    # Widening varchar -> text is a catalogue-only change in PostgreSQL: no
    # table rewrite, no scan, only a brief metadata lock. This mirrors
    # 20260819084327's widening of webhooks.url and 20260902120000's widening
    # of meetings.decline_reason.
    alter table(:video_integrations) do
      # excellent_migrations:safety-assured-for-next-line column_type_changed
      modify(:oauth_scope, :text, from: :string)
    end
  end

  # `def change` would let Ecto derive the down migration by swapping
  # `modify/3`'s arguments, rewriting the column back to varchar(255) and
  # aborting with "value too long for type character varying(255)" against
  # any oauth_scope saved longer than that, which is exactly the state this
  # migration exists to permit. Narrowing text -> varchar loses data rather
  # than merely changing storage, so this migration is intentionally one-way.
  def down do
    raise Ecto.MigrationError,
          "irreversible migration: widening video_integrations.oauth_scope to text cannot be safely " <>
            "rolled back once a scope longer than 255 characters has been stored"
  end
end
