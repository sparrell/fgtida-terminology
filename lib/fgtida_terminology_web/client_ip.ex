defmodule FgtidaTerminologyWeb.ClientIp do
  @moduledoc """
  Sets the client IP and puts it on every log line (ISC-200; ASVS V4.1.3, V15.3.4,
  V16.2.1).

  In production the site sits behind Fly's proxy, so the socket's peer is the proxy. Fly
  puts the real client address in `Fly-Client-IP`, overwriting anything the client sent.
  The header named by the `:client_ip_header` app setting (only `config/prod.exs` sets
  it) is the one source trusted; `X-Forwarded-For` never is. A value that is not an IP
  address is ignored and the peer address kept.
  """
  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    conn =
      with h when is_binary(h) <- Application.get_env(:fgtida_terminology, :client_ip_header),
           [value | _] <- Plug.Conn.get_req_header(conn, h),
           {:ok, ip} <-
             value |> String.trim() |> String.to_charlist() |> :inet.parse_strict_address() do
        %{conn | remote_ip: ip}
      else
        _ -> conn
      end

    Logger.metadata(remote_ip: conn.remote_ip |> :inet.ntoa() |> to_string())
    conn
  end
end
