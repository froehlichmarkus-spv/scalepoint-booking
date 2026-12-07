defmodule TymeslotWeb.GrowthOsBillingWebhookController do
  @moduledoc """
  Receives signed pushes from growth-os-billing.

  A valid signature for an account this app does not know is 404, so billing
  stops retrying. The database being down, or the webhook secret not being
  set yet, is 503. A bad signature is 401 and a bad payload is 400. An event
  type this app does not apply, including `refund.issued`, is 200.
  """

  use TymeslotWeb, :controller

  require Logger

  alias Tymeslot.Infrastructure.Logging.LogFormat
  alias Tymeslot.Plans.Webhook

  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, _params) do
    raw = conn.assigns[:raw_body] || ""

    {timestamp, signature} =
      Webhook.signature_headers(
        header(conn, "x-gos-timestamp"),
        header(conn, "x-gos-signature"),
        header(conn, "x-growth-os-signature")
      )

    case Webhook.verify(raw, timestamp, signature) do
      :ok ->
        raw |> Webhook.process() |> reply(conn)

      {:error, :not_configured} ->
        error(conn, 503, "not_ready")

      {:error, :invalid_signature} ->
        error(conn, 401, "invalid_signature")
    end
  end

  defp reply({:ok, :ignored}, conn), do: json(conn, %{status: "ignored"})
  defp reply({:ok, :recorded}, conn), do: json(conn, %{status: "ok"})
  defp reply({:ok, _stored}, conn), do: send_resp(conn, 200, "")

  defp reply({:error, :unknown_account}, conn), do: error(conn, 404, "unknown_account")
  defp reply({:error, :invalid_payload}, conn), do: error(conn, 400, "invalid_payload")
  defp reply({:error, :invalid_entitlement}, conn), do: error(conn, 400, "invalid_payload")
  defp reply({:error, :not_ready}, conn), do: error(conn, 503, "not_ready")

  defp reply({:error, reason}, conn) do
    Logger.error("Billing webhook failed", reason: LogFormat.reason(reason))
    send_resp(conn, 500, "")
  end

  defp error(conn, status, code) do
    conn
    |> put_status(status)
    |> json(%{error: code})
  end

  defp header(conn, name) do
    conn |> get_req_header(name) |> List.first()
  end
end
