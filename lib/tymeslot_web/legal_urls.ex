defmodule TymeslotWeb.LegalUrls do
  @moduledoc """
  The instance's own legal pages for the auth pages and the public product page.

  Each URL comes from config (set from `LEGAL_TERMS_URL`, `LEGAL_PRIVACY_URL`,
  `LEGAL_DPA_URL` and `BOOKING_LEGAL_NOTICE_URL` in `config/runtime.exs`) and
  falls back to the absolute house page. A relative fallback would resolve
  against the booking host, where these pages do not exist.
  """

  @base "https://scalepoint-ventures.com/growthos/legal"

  @spec terms() :: String.t()
  def terms, do: get(:legal_terms_url, "/terms")

  @spec privacy() :: String.t()
  def privacy, do: get(:legal_privacy_url, "/privacy")

  @spec dpa() :: String.t()
  def dpa, do: get(:legal_dpa_url, "/dpa")

  @doc "The legal notice (imprint). There is no `/imprint` page."
  @spec notice() :: String.t()
  def notice, do: get(:booking_legal_notice_url, "/notice")

  defp get(key, path) do
    case Application.get_env(:tymeslot, key) do
      url when is_binary(url) and url != "" -> url
      _unset -> @base <> path
    end
  end
end
