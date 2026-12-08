defmodule TymeslotWeb.LegalUrlsTest do
  use ExUnit.Case, async: false

  @moduletag :legal

  alias TymeslotWeb.LegalUrls

  @keys [:legal_terms_url, :legal_privacy_url, :legal_dpa_url, :booking_legal_notice_url]

  setup do
    saved = Map.new(@keys, &{&1, Application.get_env(:tymeslot, &1)})

    on_exit(fn ->
      Enum.each(saved, fn {key, value} -> Application.put_env(:tymeslot, key, value) end)
    end)
  end

  test "unset or empty config falls back to the absolute house pages" do
    Application.put_env(:tymeslot, :legal_terms_url, nil)
    Application.put_env(:tymeslot, :legal_privacy_url, "")
    Application.put_env(:tymeslot, :legal_dpa_url, nil)
    Application.put_env(:tymeslot, :booking_legal_notice_url, nil)

    assert LegalUrls.terms() == "https://scalepoint-ventures.com/growthos/legal/terms"
    assert LegalUrls.privacy() == "https://scalepoint-ventures.com/growthos/legal/privacy"
    assert LegalUrls.dpa() == "https://scalepoint-ventures.com/growthos/legal/dpa"
    assert LegalUrls.notice() == "https://scalepoint-ventures.com/growthos/legal/notice"
  end

  test "a configured URL wins" do
    Application.put_env(:tymeslot, :legal_terms_url, "https://example.com/terms")
    Application.put_env(:tymeslot, :booking_legal_notice_url, "https://example.com/notice")

    assert LegalUrls.terms() == "https://example.com/terms"
    assert LegalUrls.notice() == "https://example.com/notice"
  end
end
