defmodule Tymeslot.Plans.BillingClient.Fake do
  @moduledoc false

  @behaviour Tymeslot.Plans.BillingClient

  @impl Tymeslot.Plans.BillingClient
  def create_checkout(_user, interval, _urls) do
    case result() do
      :error -> {:error, :down}
      :noop -> {:ok, %{mode: "noop"}}
      _ok -> {:ok, %{url: "https://checkout.test/" <> interval}}
    end
  end

  @impl Tymeslot.Plans.BillingClient
  def create_portal(_user, return_url) do
    case result() do
      :error ->
        {:error, :down}

      :insecure ->
        {:ok, %{url: "http://evil.example/portal"}}

      _ok ->
        {:ok,
         %{url: "https://portal.test/session?return_url=" <> URI.encode_www_form(return_url)}}
    end
  end

  @impl Tymeslot.Plans.BillingClient
  def get_entitlement(_user_id), do: {:error, :unavailable}

  @impl Tymeslot.Plans.BillingClient
  def register_account(_user), do: :ok

  @impl Tymeslot.Plans.BillingClient
  def cancel(_user_id, _opts), do: :ok

  defp result, do: Application.get_env(:tymeslot, :billing_fake_result, :ok)
end
