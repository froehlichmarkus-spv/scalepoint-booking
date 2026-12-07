defmodule TymeslotWeb.SalesRoomFileController do
  @moduledoc """
  Sends a brochure as a download. The response cannot run as a page: it is
  an attachment, sniffing is off, and the content security policy is empty.
  """

  use TymeslotWeb, :controller

  alias Tymeslot.SalesRooms

  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"room_id" => room_id, "file_id" => file_id}) do
    with {id, ""} <- Integer.parse(room_id),
         {:ok, path, name} <- SalesRooms.public_file(id, file_id) do
      conn
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_header("content-security-policy", "default-src 'none'; sandbox")
      |> put_resp_header("content-disposition", disposition(name))
      |> put_resp_content_type("application/pdf")
      |> send_file(200, path)
    else
      _error ->
        conn
        |> put_resp_content_type("text/plain")
        |> send_resp(404, "")
    end
  end

  defp disposition(name) do
    safe =
      name
      |> to_string()
      |> String.replace(~r/[^A-Za-z0-9._ -]/u, "")
      |> String.trim()

    filename = if safe == "", do: "document.pdf", else: safe
    "attachment; filename=\"#{filename}\""
  end
end
