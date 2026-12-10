defmodule FgtidaTerminologyWeb.TrailingPunctuation do
  @moduledoc """
  Sends a link that a mail client glued to the end of a sentence back to the page it meant.

  "Sign in at https://terms.sfractal.com/signin." is linked by some mail apps with the full
  stop inside the URL, which gave a bare 404 (Siefollah, 2026-12-10). A GET or HEAD whose path
  ends in such punctuation is answered with a 301 to the same path without it (ISC-293).

  The redirect stays on this site: it is sent only when the stripped path is made of plain
  segments, so `//host.` or `/\\host.` can never become a redirect to another host (ISC-294).
  """
  import Plug.Conn

  @behaviour Plug

  # Raw punctuation and the percent-encoded forms of `"` `>` `)` `]`.
  @trailing ~r/(?:[.,;:!?)\]']|%22|%3E|%29|%5D)+\z/i
  # Plain segments only: no empty segment, no `.` at a segment's start, no `%`, no backslash.
  @plain ~r{\A(?:/[A-Za-z0-9_~-][A-Za-z0-9._~-]*)*/?\z}

  @impl true
  def init(opts), do: opts

  @impl true
  def call(%Plug.Conn{method: method, request_path: path} = conn, _opts)
      when method in ["GET", "HEAD"] and is_binary(path) do
    stripped = String.replace(path, @trailing, "")

    if stripped != path and Regex.match?(@plain, stripped) do
      location =
        if conn.query_string == "", do: stripped, else: stripped <> "?" <> conn.query_string

      conn
      |> put_resp_header("location", location)
      |> send_resp(301, "")
      |> halt()
    else
      conn
    end
  end

  def call(conn, _opts), do: conn
end
