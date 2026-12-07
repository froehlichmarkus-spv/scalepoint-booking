defmodule Tymeslot.Plans.Workers.EntitlementResync do
  @moduledoc """
  Pulls entitlements for trials, past-due accounts, subscriptions set to
  end at the period close, and periods that have ended, so a missed webhook
  does not leave a host on the wrong plan.
  """

  use Oban.Worker, queue: :plans, max_attempts: 5

  require Logger

  alias Tymeslot.Plans
  alias Tymeslot.Plans.BillingClient
  alias Tymeslot.Plans.Queries

  @spec enqueue(integer()) :: {:ok, Oban.Job.t()} | {:error, term()}
  def enqueue(user_id) when is_integer(user_id) do
    Oban.insert(new(%{"user_id" => user_id}))
  end

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"user_id" => user_id}}) when is_integer(user_id) do
    sync(user_id)
  end

  def perform(%Oban.Job{args: %{"user_id" => user_id}}) when is_binary(user_id) do
    case Integer.parse(user_id) do
      {id, ""} -> sync(id)
      _unused7 -> :ok
    end
  end

  def perform(%Oban.Job{}) do
    now = DateTime.utc_now(:second)
    ids = Queries.due_user_ids(now)

    Enum.each(ids, &sync/1)
    :ok
  end

  defp sync(user_id) do
    case BillingClient.get_entitlement(user_id) do
      {:ok, body} ->
        store_snapshot(user_id, body)

      {:error, reason} when reason in [:not_found, {:http, 404}] ->
        :ok

      {:error, _other} ->
        {:error, :retry_later}
    end
  rescue
    error in [DBConnection.ConnectionError] ->
      Logger.warning("Billing resync storage is not ready", reason: Exception.message(error))
      {:error, :retry_later}
  end

  defp store_snapshot(user_id, body) do
    payload = %{
      "data" => body["data"] || body,
      "version" => body["version"] || body["source_version"]
    }

    case Plans.upsert_entitlement(payload) do
      {:ok, _entitlement} ->
        :ok

      {:error, :unknown_account} ->
        Logger.info("Billing resync skipped an unknown account", user_id: user_id)
        :ok

      {:error, :invalid_entitlement} ->
        Logger.warning("Billing resync ignored an unreadable entitlement", user_id: user_id)
        :ok

      {:error, :not_ready} ->
        {:error, :retry_later}

      {:error, _other} ->
        {:error, :retry_later}
    end
  end
end
