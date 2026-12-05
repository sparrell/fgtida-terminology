defmodule FgtidaTerminologyWeb.SecurityHeaders do
  @moduledoc """
  Security headers on every response, static files and the BOM downloads included
  (ISC-193): no MIME sniffing, a referrer policy, and the strict CSP (no inline script,
  nothing from other origins, no framing). The endpoint runs this before `Plug.Static`;
  the router's browser pipeline sets the same values again for pages.
  """
  @behaviour Plug
  import Plug.Conn

  @csp "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; font-src 'self'; connect-src 'self'; frame-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'; object-src 'none'"

  def csp, do: @csp

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    conn
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_header("referrer-policy", "strict-origin-when-cross-origin")
    |> put_resp_header("content-security-policy", @csp)
  end
end
