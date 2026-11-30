defmodule TymeslotWeb.Dashboard.PlanBillingController do
  @moduledoc """
  Checkout and the customer portal as ordinary form posts.

  The plan page submits here, so a dropped LiveView socket still opens
  billing. The session token is the browser pipeline's CSRF check.
  """

  use TymeslotWeb, :controller

  require Logger

  alias Tymeslot.Plans.Billing
  alias Tymeslot.Plans.ReturnUrls

  @spec checkout(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def checkout(conn, params) do
    user = conn.assigns.current_user

    case Billing.open_checkout(user, params["interval"]) do
      {:ok, url} -> follow(conn, user, url)
      :ok -> redirect(conn, to: ~p"/dashboard/plan")
      {:error, reason} -> fail(conn, user, reason)
    end
  end

  @spec portal(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def portal(conn, _params) do
    user = conn.assigns.current_user

    case Billing.open_portal(user) do
      {:ok, url} -> follow(conn, user, url)
      {:error, reason} -> fail(conn, user, reason)
    end
  end

  defp follow(conn, user, url) do
    if ReturnUrls.https?(url) do
      redirect(conn, external: url)
    else
      fail(conn, user, :insecure_url)
    end
  end

  defp fail(conn, user, reason) do
    Logger.warning("Plan billing session was not opened",
      user_id: user.id,
      reason: safe_reason(reason)
    )

    conn
    |> put_flash(:error, Billing.session_failure_message())
    |> redirect(to: ~p"/dashboard/plan")
  end

  defp safe_reason(reason) when is_atom(reason), do: reason
  defp safe_reason({:http, status}) when is_integer(status), do: {:http, status}
  defp safe_reason(_other), do: :unavailable
end
