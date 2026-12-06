defmodule FgtidaTerminologyWeb.CsrfLog do
  @moduledoc """
  Logs every request refused for a missing or wrong CSRF token, with its path and client
  IP (ISC-201; ASVS V16.3.3). Phoenix still renders the 403; this only listens to the
  `[:phoenix, :error_rendered]` event it sends when it does.
  """
  require Logger

  @id "fgtida-csrf-log"

  def attach do
    :telemetry.detach(@id)
    :telemetry.attach(@id, [:phoenix, :error_rendered], &__MODULE__.handle/4, nil)
  end

  def handle(_event, _m, %{reason: %Plug.CSRFProtection.InvalidCSRFTokenError{}, conn: conn}, _) do
    ip = conn.remote_ip |> :inet.ntoa() |> to_string()

    Logger.warning(
      "refused: #{conn.method} #{conn.request_path} had a bad or missing CSRF token, from #{ip}"
    )
  end

  def handle(_event, _m, _meta, _), do: :ok
end
