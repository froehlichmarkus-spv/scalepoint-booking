defmodule Tymeslot.Plans.Billing do
  @moduledoc """
  The only door from the dashboard to growth-os-billing.

  Checkout and the customer portal call these functions. Registration,
  cancellation and entitlement reads use the same behaviour,
  `Tymeslot.Plans.BillingClient`. Runtime uses the HTTP client when the
  billing URL and API key are set, and the stub otherwise. Signed entitlement
  events come back only to `POST /webhooks/growth-os-billing`.
  """

  use Gettext, backend: TymeslotWeb.Gettext

  alias Tymeslot.Plans
  alias Tymeslot.Plans.BillingClient
  alias Tymeslot.Plans.BillingClient.HTTP
  alias Tymeslot.Plans.PortalLink
  alias Tymeslot.Plans.ReturnUrls
  alias TymeslotWeb.ErrorHTML

  @spec checkout(map(), String.t(), map()) :: {:ok, map()} | {:error, term()}
  def checkout(user, interval, urls \\ %{}) do
    BillingClient.create_checkout(user, interval, urls)
  end

  @spec portal(map(), String.t()) :: {:ok, map()} | {:error, term()}
  def portal(user, return_url) do
    BillingClient.create_portal(user, return_url)
  end

  @doc """
  Opens checkout for `month` or `year`.

  `:ok` means billing accepted the call and has no page to open (`mode: noop`).
  """
  @spec open_checkout(map(), String.t()) :: {:ok, String.t()} | :ok | {:error, term()}
  def open_checkout(user, interval) when interval in ["month", "year"] do
    case checkout(user, interval, checkout_urls()) do
      {:ok, %{url: url}} when is_binary(url) and url != "" -> {:ok, url}
      {:ok, %{mode: "noop"}} -> :ok
      {:error, reason} -> {:error, reason}
      _other -> {:error, :missing_url}
    end
  end

  def open_checkout(_user, _interval), do: {:error, :invalid_interval}

  @doc """
  Opens the customer portal.

  A stored `acc_` reference uses the signed portal link. Otherwise billing
  creates the session and receives `portal_return_url/0`, an absolute https
  address.
  """
  @spec open_portal(map()) :: {:ok, String.t()} | {:error, term()}
  def open_portal(user) do
    case signed_portal(user) do
      {:ok, url} -> {:ok, url}
      :fallback -> portal_session(user)
    end
  end

  @spec checkout_urls() :: %{success: String.t(), cancel: String.t()}
  def checkout_urls, do: ReturnUrls.checkout()

  @spec portal_return_url() :: String.t()
  def portal_return_url, do: ReturnUrls.portal()

  @doc "True only while the configured HTTP client gets a 2xx from `/healthz`."
  @spec healthy?() :: boolean()
  def healthy? do
    Application.get_env(:tymeslot, :billing_client) == HTTP and HTTP.health() == :ok
  end

  @doc """
  Sentence shown while growth-os-billing is not connected.

  Always the informal German catalog entry, with the product name and the
  support address.
  """
  @spec unavailable_message() :: String.t()
  def unavailable_message do
    Gettext.with_locale(TymeslotWeb.Gettext, "de", fn ->
      dgettext(
        "plans",
        "BookDesk24 billing is not connected yet. Try again later or write to %{email}.",
        email: ErrorHTML.support_email()
      )
    end)
  end

  @doc """
  Shown when billing answered `/healthz` but this checkout or portal call failed.
  """
  @spec action_failed_message() :: String.t()
  def action_failed_message do
    "Das hat nicht geklappt. Versuch es noch einmal. That didn't work. Try again."
  end

  @doc "Shown when checkout or the portal did not return a page to open."
  @spec session_failure_message() :: String.t()
  def session_failure_message do
    if healthy?(), do: action_failed_message(), else: unavailable_message()
  end

  @doc """
  Shown when a pro-rata charge fails and billing returns `?billing=payment_failed`.
  """
  @spec payment_failed_message() :: String.t()
  def payment_failed_message do
    "Die Zahlung ist nicht durchgegangen. Aktualisiere deine Karte in der Abrechnung. " <>
      "Payment didn't go through. Update your card in billing."
  end

  defp signed_portal(user) do
    case account_ref(user) do
      ref when is_binary(ref) ->
        case PortalLink.build(ref) do
          {:ok, url} -> {:ok, url}
          _error -> :fallback
        end

      _missing ->
        :fallback
    end
  end

  defp portal_session(user) do
    case portal(user, portal_return_url()) do
      {:ok, %{url: url}} when is_binary(url) and url != "" -> {:ok, url}
      {:error, reason} -> {:error, reason}
      _other -> {:error, :missing_url}
    end
  end

  defp account_ref(user) do
    case user_id(user) do
      id when is_integer(id) ->
        case Plans.get_entitlement(id) do
          %{billing_account_ref: "acc_" <> _rest = ref} -> ref
          _other -> nil
        end

      _missing ->
        nil
    end
  end

  defp user_id(%{id: id}) when is_integer(id) and id > 0, do: id
  defp user_id(_user), do: nil
end
