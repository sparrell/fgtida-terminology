defmodule FgtidaTerminology.GitHubApp do
  @moduledoc """
  The site's GitHub credential in production: a GitHub App installed on the proposal
  repository only (threat model E1, ISC-212..216).

  The site signs a short-lived JWT with the app's private key, asks GitHub which
  installation covers the repository, and exchanges the JWT for an installation token
  limited to that repository and to contents and pull-requests write. Every call goes
  over HTTPS with the certificate and host name checked.

  Nothing here logs or returns the key, the JWT or a token (ISC-215): errors carry a
  status code or GitHub's own short message, never a credential.

  The HTTP function is the `:github_http` app setting, so tests can stand in for GitHub.
  It takes `(method, url, headers, body)` and returns `{:ok, status, body}` or
  `{:error, reason}`.
  """
  require Logger

  @api "https://api.github.com"
  @permissions %{contents: "write", pull_requests: "write"}

  def app_id, do: Application.get_env(:fgtida_terminology, :github_app_id)
  # The key as PEM text, or as one line of base64 of that text (easier to set as a secret).
  defp private_key do
    case Application.get_env(:fgtida_terminology, :github_app_private_key) do
      "-----BEGIN" <> _ = pem ->
        pem

      other when is_binary(other) ->
        case Base.decode64(String.trim(other), ignore: :whitespace) do
          {:ok, "-----BEGIN" <> _ = pem} -> pem
          _ -> other
        end

      nil ->
        nil
    end
  end

  @doc "True when both the app id and the private key are set."
  def configured?, do: is_binary(app_id()) and is_binary(private_key())

  @doc """
  Refuse to start with app settings that cannot work (ISC-214). With neither set the
  site starts and only proposals are off. The message never includes the key.
  """
  def check! do
    case {app_id(), private_key()} do
      {nil, nil} ->
        :ok

      {id, pem} when is_binary(id) and is_binary(pem) ->
        if not (id =~ ~r/^\d+$/), do: raise("GITHUB_APP_ID is not a number")

        if decode_key(pem) == :error,
          do: raise("GITHUB_APP_PRIVATE_KEY is not a readable RSA private key")

        :ok

      _ ->
        raise "GITHUB_APP_ID and GITHUB_APP_PRIVATE_KEY must be set together"
    end
  end

  defp decode_key(pem) do
    with [entry | _] <- :public_key.pem_decode(pem),
         key when elem(key, 0) == :RSAPrivateKey <- :public_key.pem_entry_decode(entry) do
      {:ok, key}
    else
      _ -> :error
    end
  rescue
    _ -> :error
  end

  @doc "A JWT for the app, valid for nine minutes, signed RS256 with its private key."
  def jwt(now \\ System.system_time(:second)) do
    {:ok, key} = decode_key(private_key())
    header = b64(JSON.encode!(%{alg: "RS256", typ: "JWT"}))
    # Issued a minute in the past, as GitHub advises, to allow for clock drift.
    claims = b64(JSON.encode!(%{iat: now - 60, exp: now + 540, iss: app_id()}))
    input = header <> "." <> claims
    input <> "." <> b64(:public_key.sign(input, :sha256, key))
  end

  defp b64(bin), do: Base.url_encode64(bin, padding: false)

  @doc """
  An installation token for `repo` ("owner/name") and nothing else: this repository,
  contents write and pull-requests write (ISC-213). Returns `{:ok, token}` or
  `{:error, message}` with a message safe to show an editor.
  """
  def token(repo) do
    [_owner, name] = String.split(repo, "/", parts: 2)
    jwt = jwt()

    with {:ok, 200, %{"id" => id}} <- request(:get, "/repos/#{repo}/installation", nil, jwt),
         ask = %{repositories: [name], permissions: @permissions},
         {:ok, 201, %{"token" => token}} <-
           request(:post, "/app/installations/#{id}/access_tokens", ask, jwt) do
      {:ok, token}
    else
      other ->
        Logger.warning("github app: no installation token (#{outcome(other)})")
        {:error, "The site could not sign in to GitHub. Tell the maintainers."}
    end
  end

  defp outcome({:ok, status, _}), do: "status #{status}"
  defp outcome({:error, _}), do: "no answer"

  @doc """
  One call to the GitHub REST API. `body` is a map (sent as JSON) or nil. Returns
  `{:ok, status, decoded_body}` (body nil when empty or not JSON) or `{:error, :network}`.
  """
  def request(method, path, body, credential) do
    http = Application.get_env(:fgtida_terminology, :github_http, &httpc/4)

    headers = [
      {"authorization", "Bearer " <> credential},
      {"accept", "application/vnd.github+json"},
      {"x-github-api-version", "2022-11-28"},
      {"user-agent", "fgtida-terminology"}
    ]

    case http.(method, @api <> path, headers, body && JSON.encode!(body)) do
      {:ok, status, raw} ->
        decoded =
          case JSON.decode(raw || "") do
            {:ok, map} -> map
            _ -> nil
          end

        {:ok, status, decoded}

      {:error, _} ->
        Logger.warning(
          "github app: #{method} #{String.replace(path, ~r/\?.*/, "")} got no answer"
        )

        {:error, :network}
    end
  end

  @doc "TLS options for every GitHub call: certificate and host name checked (ISC-216)."
  def ssl_opts do
    [
      verify: :verify_peer,
      cacerts: :public_key.cacerts_get(),
      depth: 5,
      customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
    ]
  end

  defp httpc(method, url, headers, body) do
    hs = for {k, v} <- headers, do: {String.to_charlist(k), String.to_charlist(v)}

    req =
      if body,
        do: {String.to_charlist(url), hs, ~c"application/json", body},
        else: {String.to_charlist(url), hs}

    opts = [ssl: ssl_opts(), timeout: 15_000, connect_timeout: 5_000, autoredirect: false]

    case :httpc.request(method, req, opts, body_format: :binary) do
      {:ok, {{_, status, _}, _headers, resp}} -> {:ok, status, resp}
      {:error, reason} -> {:error, reason}
    end
  end
end
