defmodule FgtidaTerminologyWeb.SecurityHeadersTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  @tag isc: 53
  test "ISC-53 pages carry a strict CSP with no inline script", %{conn: conn} do
    conn = get(conn, ~p"/search")
    [csp] = get_resp_header(conn, "content-security-policy")
    assert csp =~ "script-src 'self'"
    assert csp =~ "frame-ancestors 'none'"
    refute csp =~ "unsafe-inline"
    refute csp =~ "unsafe-eval"
    refute html_response(conn, 200) =~ ~r/<script(?![^>]*\bsrc=)[^>]*>/
  end

  @tag isc: 43
  test "ISC-43 the dev server binds 127.0.0.1 only" do
    config = Config.Reader.read!("config/dev.exs", env: :dev)
    http = config[:fgtida_terminology][FgtidaTerminologyWeb.Endpoint][:http]
    assert http[:ip] == {127, 0, 0, 1}
  end
end
