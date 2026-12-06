defmodule FgtidaTerminologyWeb.RateLimitPlug do
  @moduledoc """
  Turns a `FgtidaTerminology.RateLimit` refusal into `429 Too Many Requests` with a
  `Retry-After` header, and logs it (ISC-198, ISC-199). Sign-in refusals are logged by
  client IP, never by address; proposal refusals by editor name.
  """
  import Plug.Conn
  require Logger

  alias FgtidaTerminology.RateLimit

  @doc "Sign-in posts: 10 per client IP in 10 minutes (threat model D1)."
  def signin(conn, _opts) do
    limit(conn, [{:signin_ip, ip(conn), 10, 600}], "sign-in from #{ip(conn)}")
  end

  @doc "Proposals: 10 per editor and 20 per client IP in an hour (threat model D2)."
  def propose(%{method: "POST"} = conn, _opts) do
    editor = conn.assigns[:current_editor]
    who = if editor, do: editor.name, else: "an editor"

    checks =
      [{:propose_ip, ip(conn), 20, 3600}] ++
        if(editor, do: [{:propose_editor, editor.email, 10, 3600}], else: [])

    limit(conn, checks, "proposal from #{who} at #{ip(conn)}")
  end

  def propose(conn, _opts), do: conn

  # Every check is counted, so a refused request still uses up its turn on each limit.
  defp limit(conn, checks, what) do
    refusals =
      for {bucket, key, n, window} <- checks,
          {:error, s} <- [RateLimit.hit(bucket, key, n, window)],
          do: s

    case refusals do
      [] ->
        conn

      waits ->
        wait = Enum.max(waits)
        Logger.warning("rate limited: #{what}; retry in #{wait} s")

        conn
        |> put_resp_header("retry-after", Integer.to_string(wait))
        |> put_resp_content_type("text/plain")
        |> send_resp(429, "Too many requests. Try again in #{div(wait + 59, 60)} minutes.\n")
        |> halt()
    end
  end

  defp ip(conn), do: conn.remote_ip |> :inet.ntoa() |> to_string()
end
