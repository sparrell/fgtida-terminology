defmodule FgtidaTerminologyWeb.GitHubAppTest do
  # Not async: switches the app to the GitHub App route with a throwaway key and a fake GitHub.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import ExUnit.CaptureLog
  alias FgtidaTerminology.{GitHubApp, Proposals}

  # Built from parts so nothing shaped like a real token is in a tracked file.
  @token "ghs" <> "_" <> "FAKEinstallationTOKEN0123456789"
  @keys [:github_backend, :github_app_id, :github_app_private_key, :github_http, :gh_runner]

  setup do
    old = for k <- @keys, do: {k, Application.get_env(:fgtida_terminology, k)}
    key = :public_key.generate_key({:rsa, 2048, 65_537})
    pem = :public_key.pem_encode([:public_key.pem_entry_encode(:RSAPrivateKey, key)])
    me = self()

    Application.put_env(:fgtida_terminology, :github_backend, :app)
    Application.put_env(:fgtida_terminology, :github_app_id, "424242")
    Application.put_env(:fgtida_terminology, :github_app_private_key, pem)
    # Any use of gh on the app route is a failure (ISC-212).
    Application.put_env(:fgtida_terminology, :gh_runner, fn args ->
      send(me, {:gh, args})
      {"", 1}
    end)

    fake(fn _, _, _ -> nil end)

    on_exit(fn ->
      for {k, v} <- old do
        if v,
          do: Application.put_env(:fgtida_terminology, k, v),
          else: Application.delete_env(:fgtida_terminology, k)
      end
    end)

    {:ok, key: key, pem: pem}
  end

  # A fake GitHub. `override` may answer a call first; nil falls through to the usual answers.
  defp fake(override) do
    me = self()

    Application.put_env(:fgtida_terminology, :github_http, fn method, url, headers, body ->
      path = String.replace_prefix(url, "https://api.github.com", "")
      json = body && JSON.decode!(body)
      send(me, {:http, method, path, Map.new(headers), json})

      with nil <- override.(method, path, json) do
        cond do
          path =~ ~r{/installation$} ->
            {:ok, 200, ~s({"id": 99})}

          path =~ "/access_tokens" ->
            {:ok, 201, JSON.encode!(%{token: @token})}

          path =~ "/git/ref/heads/main" ->
            {:ok, 200, ~s({"object": {"sha": "abc123"}})}

          method == :get and path =~ "/contents/" ->
            {:ok, 404, ~s({"message": "Not Found"})}

          path =~ "/pulls" ->
            {:ok, 201, ~s({"html_url": "https://github.com/o/r/pull/9", "number": 9})}

          true ->
            {:ok, 201, "{}"}
        end
      end
    end)
  end

  defp calls do
    receive do
      {:http, m, p, h, j} -> [{m, p, h, j} | calls()]
    after
      0 -> []
    end
  end

  defp proposal,
    do: %{
      entry_id: "x-site-20261206-1",
      term: "x",
      path: "data/fgtida/terms/x.yaml",
      content: "a: 1\n"
    }

  defp editor, do: %{name: "Ada Editor", organization: "Example Org"}
  defp unb64(s), do: s |> Base.url_decode64!(padding: false)

  @tag isc: 212
  test "ISC-212 the app signs a short RS256 JWT and uses no gh command", %{key: key} do
    [h, c, sig] = String.split(GitHubApp.jwt(1_000_000), ".")
    assert JSON.decode!(unb64(h)) == %{"alg" => "RS256", "typ" => "JWT"}
    claims = JSON.decode!(unb64(c))
    assert claims["iss"] == "424242"
    assert claims["exp"] - claims["iat"] <= 600 and claims["exp"] > 1_000_000
    {:RSAPrivateKey, _, n, e, _, _, _, _, _, _, _} = key
    assert :public_key.verify(h <> "." <> c, :sha256, unb64(sig), {:RSAPublicKey, n, e})

    assert {:ok, "https://github.com/o/r/pull/9"} = Proposals.open_pr(proposal(), editor(), nil)
    refute_received {:gh, _}
    assert Enum.all?(calls(), fn {_, path, _, _} -> String.starts_with?(path, "/") end)
  end

  @tag isc: 213
  test "ISC-213 the token is asked for this repository and two write permissions only" do
    assert {:ok, @token} = GitHubApp.token("o/r")

    [
      {:get, "/repos/o/r/installation", h1, nil},
      {:post, "/app/installations/99/access_tokens", _, ask}
    ] = calls()

    assert h1["authorization"] =~ ~r/^Bearer eyJ/

    assert ask == %{
             "repositories" => ["r"],
             "permissions" => %{"contents" => "write", "pull_requests" => "write"}
           }
  end

  @tag isc: 214
  test "ISC-214 secrets come from the two settings; unset refuses a proposal, a bad key refuses the start",
       %{conn: conn, pem: pem} do
    runtime = File.read!("config/runtime.exs")
    assert runtime =~ ~s|System.get_env("GITHUB_APP_ID")|
    assert runtime =~ ~s|System.get_env("GITHUB_APP_PRIVATE_KEY")|
    assert runtime =~ "github_backend: :app"
    assert File.read!("lib/fgtida_terminology/application.ex") =~ "GitHubApp.check!()"

    assert GitHubApp.check!() == :ok
    # a base64 copy of the key is accepted too (one line, easier to set as a secret)
    Application.put_env(:fgtida_terminology, :github_app_private_key, Base.encode64(pem))
    assert GitHubApp.check!() == :ok
    assert [_, _, _] = String.split(GitHubApp.jwt(), ".")

    Application.put_env(:fgtida_terminology, :github_app_private_key, "not a key")
    e = assert_raise RuntimeError, fn -> GitHubApp.check!() end
    assert e.message =~ "GITHUB_APP_PRIVATE_KEY" and not (e.message =~ "not a key")

    Application.delete_env(:fgtida_terminology, :github_app_private_key)
    assert_raise RuntimeError, ~r/set together/, fn -> GitHubApp.check!() end

    Application.delete_env(:fgtida_terminology, :github_app_id)
    assert GitHubApp.check!() == :ok
    assert {:error, msg} = Proposals.fetch_main("data/fgtida/terms/x.yaml")
    assert msg =~ "not switched on"
    assert {:error, _} = Proposals.open_pr(proposal(), editor(), nil)
    assert calls() == []
    assert html_response(get(conn, ~p"/search"), 200) =~ "Terms and candidate definitions"
  end

  @tag isc: 215
  test "ISC-215 no key, JWT or token in a log line or an error message", %{pem: pem} do
    fake(fn method, path, _ ->
      cond do
        path =~ "/pulls" -> {:ok, 500, JSON.encode!(%{message: "boom"})}
        method == :put -> {:error, :timeout}
        true -> nil
      end
    end)

    {results, log} =
      with_log(fn ->
        a = Proposals.open_pr(proposal(), editor(), nil)

        fake(fn _, path, _ ->
          if path =~ "/pulls", do: {:ok, 500, JSON.encode!(%{message: "boom"})}
        end)

        b = Proposals.open_pr(proposal(), editor(), nil)

        fake(fn _, path, _ ->
          if path =~ "access_tokens", do: {:ok, 401, ~s({"message": "Bad credentials"})}
        end)

        c = Proposals.open_pr(proposal(), editor(), nil)
        [a, b, c]
      end)

    assert Enum.all?(results, &match?({:error, _}, &1))
    body = String.slice(pem, 40, 60)

    for text <- [log | Enum.map(results, &elem(&1, 1))] do
      refute text =~ @token
      refute text =~ "eyJ"
      refute text =~ body
      refute text =~ "PRIVATE KEY"
    end

    assert log =~ "github app"
  end

  @tag isc: 216
  test "ISC-216 GitHub calls check the certificate and the host name" do
    opts = GitHubApp.ssl_opts()
    assert opts[:verify] == :verify_peer
    assert length(opts[:cacerts]) > 10
    assert is_function(opts[:customize_hostname_check][:match_fun])
    src = File.read!("lib/fgtida_terminology/github_app.ex")
    assert src =~ ~s(@api "https://api.github.com") and src =~ "ssl: ssl_opts()"
    refute src =~ "verify_none"
    # the release starts the HTTP and TLS applications the client needs
    assert File.read!("mix.exs") =~
             "extra_applications: [:logger, :runtime_tools, :inets, :ssl, :public_key]"
  end

  @tag isc: 217
  test "ISC-217 the app opens the same pull request, and a failure deletes the branch" do
    assert {:ok, "https://github.com/o/r/pull/9"} =
             Proposals.open_pr(proposal(), editor(), "oldsha")

    all = calls()
    repo = "/repos/" <> Proposals.repo()
    find = fn m, p -> Enum.find(all, fn {mm, pp, _, _} -> mm == m and pp == repo <> p end) end

    {_, _, _, ref} = find.(:post, "/git/refs")
    assert ref == %{"ref" => "refs/heads/site-proposal/x-site-20261206-1", "sha" => "abc123"}
    {_, _, h, put} = find.(:put, "/contents/data/fgtida/terms/x.yaml")
    assert h["authorization"] == "Bearer " <> @token
    assert put["branch"] == "site-proposal/x-site-20261206-1" and put["sha"] == "oldsha"
    assert Base.decode64!(put["content"]) == "a: 1\n"
    {_, _, _, pr} = find.(:post, "/pulls")
    assert pr["base"] == "main" and pr["head"] == "site-proposal/x-site-20261206-1"
    assert String.starts_with?(pr["body"], "<!-- site-proposal-entries: x-site-20261206-1 -->")
    assert pr["body"] =~ "Ada Editor (Example Org)"
    assert {_, _, _, %{"labels" => ["site-proposal"]}} = find.(:post, "/issues/9/labels")
    refute find.(:delete, "/git/refs/heads/site-proposal/x-site-20261206-1")

    fake(fn _, path, _ ->
      if path =~ "/pulls", do: {:ok, 422, ~s({"message": "Validation Failed"})}
    end)

    assert {:error, msg} = Proposals.open_pr(proposal(), editor(), nil)
    assert msg =~ "422"

    assert Enum.any?(calls(), fn {m, p, _, _} ->
             m == :delete and p == repo <> "/git/refs/heads/site-proposal/x-site-20261206-1"
           end)
  end

  @tag isc: 217
  test "ISC-217 the current file is read from main through the app" do
    fake(fn method, path, _ ->
      if method == :get and path =~ "/contents/",
        do: {:ok, 200, JSON.encode!(%{content: Base.encode64("term: x\n") <> "\n", sha: "f00"})}
    end)

    assert {:ok, "term: x\n", "f00"} = Proposals.fetch_main("data/fgtida/terms/x.yaml")

    Application.put_env(:fgtida_terminology, :github_http, fn _, _, _, _ ->
      {:error, :nxdomain}
    end)

    {result, _log} = with_log(fn -> Proposals.fetch_main("data/x.yaml") end)
    assert {:error, _} = result
  end

  @tag isc: 218
  test "ISC-218 development and tests use gh and need no app secret" do
    for k <- [:github_backend, :github_app_id, :github_app_private_key],
        do: Application.delete_env(:fgtida_terminology, k)

    me = self()

    Application.put_env(:fgtida_terminology, :gh_runner, fn args ->
      send(me, {:gh, args})
      {"Not Found", 1}
    end)

    assert {:ok, nil, nil} = Proposals.fetch_main("data/fgtida/terms/x.yaml")
    assert_received {:gh, ["api" | _]}
    assert calls() == []

    for f <- ~w(config/config.exs config/dev.exs config/test.exs),
        do: refute(File.read!(f) =~ "github_backend")
  end
end
