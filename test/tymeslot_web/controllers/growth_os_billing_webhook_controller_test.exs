defmodule TymeslotWeb.GrowthOsBillingWebhookControllerTest do
  use TymeslotWeb.ConnCase, async: false

  @moduletag :payments
  @moduletag :controllers

  import Ecto.Query
  import ExUnit.CaptureLog
  import Tymeslot.ConfigTestHelpers
  import Tymeslot.Factory

  alias Tymeslot.Plans
  alias Tymeslot.Plans.Entitlement
  alias Tymeslot.Plans.WebhookDelivery
  alias Tymeslot.Repo

  @secret "webhook-controller-secret"

  setup do
    with_config(:tymeslot, plans: [webhook_secret: @secret, past_due_grace_days: 7])
    :ok
  end

  test "a signed event for an unknown account is 404 and is not retried as a crash", %{conn: conn} do
    body =
      event("evt_unknown", "entitlement.updated", %{
        "external_user_id" => "booking:refund-smoke-0712",
        "plan" => "pro",
        "status" => "active"
      })

    log =
      capture_log(fn ->
        conn = signed_post(conn, body)

        assert json_response(conn, 404) == %{"error" => "unknown_account"}
      end)

    assert log =~ "unknown account"
    assert log =~ "booking:refund-smoke-0712"
    refute log =~ "stacktrace"
    refute log =~ "** ("
    assert Repo.aggregate(Entitlement, :count, :id) == 0
  end

  test "billing webhooks are not ready until the secret is configured", %{conn: conn} do
    with_config(:tymeslot, plans: [])

    body = event("evt_ready", "entitlement.updated", %{"plan" => "pro", "status" => "active"})
    conn = signed_post(conn, body, secret: "")

    assert json_response(conn, 503) == %{"error" => "not_ready"}
  end

  test "a bad signature is 401", %{conn: conn} do
    body = event("evt_sig", "entitlement.updated", %{"plan" => "pro", "status" => "active"})

    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> put_req_header("x-gos-timestamp", timestamp())
      |> put_req_header("x-gos-signature", "v1=" <> String.duplicate("ab", 32))
      |> assign(:raw_body, body)
      |> post("/webhooks/growth-os-billing", body)

    assert json_response(conn, 401) == %{"error" => "invalid_signature"}
  end

  test "a refund is acknowledged once and does not change the plan", %{conn: conn} do
    user = insert(:user)

    body =
      event("evt_refund_0712", "refund.issued", %{
        "external_user_id" => "booking:#{user.id}",
        "amount" => 500,
        "currency" => "eur"
      })

    first = signed_post(conn, body)
    assert json_response(first, 200) == %{"status" => "ok"}
    assert Plans.get_entitlement(user.id) == nil

    second = signed_post(conn, body)
    assert second.status == 200

    count =
      Repo.aggregate(from(d in WebhookDelivery, where: d.event_id == "evt_refund_0712"), :count)

    assert count == 1
  end

  test "an unknown event type is ignored", %{conn: conn} do
    body =
      event("evt_other", "invoice.paid", %{
        "external_user_id" => "booking:refund-smoke-0712"
      })

    conn = signed_post(conn, body)

    assert json_response(conn, 200) == %{"status" => "ignored"}
  end

  test "a signed payload without an event id is 400", %{conn: conn} do
    conn = signed_post(conn, Jason.encode!(%{"type" => "entitlement.updated"}))

    assert json_response(conn, 400) == %{"error" => "invalid_payload"}
  end

  defp signed_post(conn, body, opts \\ []) do
    secret = Keyword.get(opts, :secret, @secret)
    ts = timestamp()
    mac = Base.encode16(:crypto.mac(:hmac, :sha256, secret, "#{ts}.#{body}"), case: :lower)

    conn
    |> put_req_header("content-type", "application/json")
    |> put_req_header("x-gos-timestamp", ts)
    |> put_req_header("x-gos-signature", "v1=" <> mac)
    |> assign(:raw_body, body)
    |> post("/webhooks/growth-os-billing", body)
  end

  defp event(id, type, data) do
    Jason.encode!(%{
      "id" => id,
      "type" => type,
      "version" => 1,
      "data" => data
    })
  end

  defp timestamp, do: Integer.to_string(System.system_time(:second))
end
