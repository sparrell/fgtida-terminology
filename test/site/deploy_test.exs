defmodule FgtidaTerminologyWeb.DeployTest do
  # Phase 5 step 4, the production release (ISC-198..204; threat model D1, D2, E3).
  # Not async: shared rate-limit table, editor list, fake `gh` and app settings.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import ExUnit.CaptureLog
  import FgtidaTerminology.TermsFixtures, only: [tmp_dir: 1]
  alias FgtidaTerminology.{Editors, RateLimit}
  alias FgtidaTerminology.Auth.Codes
  alias FgtidaTerminologyWeb.CurrentEditor

  # Built from parts so no literal address is in a tracked file (ISC-8).
  @cy "cy" <> "@" <> "example.test"
  @list "- name: Cy Editor\n  email: #{@cy}\n  organization: Example Org\n  role: proposer\n"

  setup do
    file = Path.join(tmp_dir("deploy-editors"), "editors.yaml")
    File.write!(file, @list)
    me = self()

    saved =
      for k <- [:editors_file, :editors_yaml, :gh_runner, :rate_limit, :client_ip_header],
          do: {k, Application.get_env(:fgtida_terminology, k)}

    Application.put_env(:fgtida_terminology, :editors_file, file)
    Application.put_env(:fgtida_terminology, :rate_limit, enabled: true)

    Application.put_env(:fgtida_terminology, :gh_runner, fn args ->
      send(me, {:gh, args})

      case args do
        ["api" | _] ->
          all = Enum.join(args, " ")

          cond do
            all =~ "git/ref/heads/main" -> {"abc123\n", 0}
            all =~ "contents/" and "PUT" not in args -> {"Not Found", 1}
            true -> {"{}", 0}
          end

        ["label" | _] ->
          {"", 0}

        ["pr", "create" | _] ->
          {"https://github.com/o/r/pull/7\n", 0}
      end
    end)

    RateLimit.reset()
    Codes.reset()

    on_exit(fn ->
      for {k, v} <- saved do
        if v,
          do: Application.put_env(:fgtida_terminology, k, v),
          else: Application.delete_env(:fgtida_terminology, k)
      end

      RateLimit.reset()
    end)

    :ok
  end

  defp from(conn, ip), do: %{conn | remote_ip: ip}

  defp signed_in(conn),
    do: init_test_session(conn, CurrentEditor.session_for(@cy, System.system_time(:second)))

  defp proposal(n),
    do: %{"proposal" => %{"term" => "Zebra #{n}", "text" => "Stripes #{n}.", "source" => "new"}}

  defp prs do
    receive do
      {:gh, ["pr", "create" | _]} -> 1 + prs()
      {:gh, _} -> prs()
    after
      0 -> 0
    end
  end

  @tag isc: 198
  test "ISC-198 each IP gets 10 sign-in posts in 10 minutes, then 429, logged by IP only", %{
    conn: conn
  } do
    ip = {198, 51, 100, 4}

    # Both sign-in posts count against one limit.
    for i <- 1..10 do
      path = if rem(i, 2) == 0, do: ~p"/signin", else: ~p"/signin/code"

      c =
        conn
        |> from(ip)
        |> post(path, %{"signin" => %{"email" => @cy, "code" => "000000"}})

      assert c.status == 200, "post #{i} was refused"
    end

    log =
      capture_log(fn ->
        c = conn |> from(ip) |> post(~p"/signin", %{"signin" => %{"email" => @cy}})
        assert c.status == 429
        [after_s] = get_resp_header(c, "retry-after")
        assert String.to_integer(after_s) in 1..600
      end)

    assert log =~ "198.51.100.4"
    refute log =~ "example.test"

    # Another IP is not held back, and reading the site is never limited.
    assert conn
           |> from({198, 51, 100, 5})
           |> post(~p"/signin", %{"signin" => %{"email" => @cy}})
           |> Map.get(:status) == 200

    assert conn |> from(ip) |> get(~p"/signin") |> Map.get(:status) == 200
  end

  @tag isc: 199
  test "ISC-199 an editor gets 10 proposals an hour and an IP 20; the next opens no pull request",
       %{conn: conn} do
    for n <- 1..10 do
      c =
        conn
        |> from({198, 51, 100, rem(n, 3) + 10})
        |> signed_in()
        |> post(~p"/propose", proposal(n))

      assert c.status == 200, "proposal #{n} was refused"
    end

    assert prs() == 10

    log =
      capture_log(fn ->
        c = conn |> from({198, 51, 100, 99}) |> signed_in() |> post(~p"/propose", proposal(11))
        assert c.status == 429
        assert [_] = get_resp_header(c, "retry-after")
      end)

    assert prs() == 0
    assert log =~ "Cy Editor"
    refute log =~ "example.test"

    # Per IP: a second editor list entry is not needed; the IP limit counts every editor.
    RateLimit.reset()

    for n <- 1..20 do
      assert RateLimit.hit(:propose_ip, "203.0.113.1", 20, 3600) == :ok, "hit #{n}"
    end

    assert {:error, s} = RateLimit.hit(:propose_ip, "203.0.113.1", 20, 3600)
    assert s in 1..3600

    c = conn |> from({203, 0, 113, 1}) |> signed_in() |> post(~p"/propose", proposal(1))
    assert c.status == 429
    assert prs() == 0
  end

  @tag isc: 199
  test "ISC-199 a window that has passed lets requests through again" do
    for _ <- 1..3, do: assert(RateLimit.hit(:t, "k", 3, 60, 1_000_020) == :ok)
    assert {:error, 60} = RateLimit.hit(:t, "k", 3, 60, 1_000_020)
    assert RateLimit.hit(:t, "k", 3, 60, 1_000_080) == :ok
  end

  @tag isc: 200
  test "ISC-200 the client IP comes only from Fly-Client-IP, and is in the log metadata", %{
    conn: conn
  } do
    Application.put_env(:fgtida_terminology, :client_ip_header, "fly-client-ip")

    c = conn |> put_req_header("fly-client-ip", "203.0.113.7") |> get(~p"/about")
    assert c.remote_ip == {203, 0, 113, 7}
    assert Logger.metadata()[:remote_ip] == "203.0.113.7"

    v6 = build_conn() |> put_req_header("fly-client-ip", "2001:db8::1") |> get(~p"/about")
    assert v6.remote_ip == {8193, 3512, 0, 0, 0, 0, 0, 1}

    # X-Forwarded-For is never trusted, and a header that is not an address is ignored.
    xff = build_conn() |> put_req_header("x-forwarded-for", "203.0.113.8") |> get(~p"/about")
    assert xff.remote_ip == {127, 0, 0, 1}

    bad = build_conn() |> put_req_header("fly-client-ip", "not-an-ip") |> get(~p"/about")
    assert bad.remote_ip == {127, 0, 0, 1}

    # Without the setting (dev, test) the header is ignored.
    Application.delete_env(:fgtida_terminology, :client_ip_header)
    off = build_conn() |> put_req_header("fly-client-ip", "203.0.113.7") |> get(~p"/about")
    assert off.remote_ip == {127, 0, 0, 1}

    # Every request log line carries the IP.
    fmt = Application.get_env(:logger, :default_formatter)
    assert :remote_ip in fmt[:metadata]
  end

  @tag isc: 201
  test "ISC-201 a request with a bad CSRF token is logged with path and IP, and gets 403" do
    conn =
      build_conn()
      |> Plug.Conn.put_private(:plug_skip_csrf_protection, false)
      |> from({198, 51, 100, 23})

    log =
      capture_log(fn ->
        {status, _, _} =
          assert_error_sent(403, fn ->
            post(conn, ~p"/signin", %{"signin" => %{"email" => @cy}, "_csrf_token" => "forged"})
          end)

        assert status == 403
      end)

    assert log =~ "CSRF"
    assert log =~ "/signin"
    assert log =~ "198.51.100.23"
  end

  @tag isc: 203
  test "ISC-203 fly.toml runs one always-on machine over HTTPS and holds no secret; secrets documented" do
    toml = File.read!("fly.toml")
    assert toml =~ ~r/^\s*min_machines_running\s*=\s*1\s*$/m
    assert toml =~ ~r/^\s*auto_stop_machines\s*=\s*["']?(off|false)["']?\s*$/m
    assert toml =~ ~r/^\s*force_https\s*=\s*true\s*$/m
    assert toml =~ ~r/PHX_HOST\s*=\s*["']terms\.sfractal\.com["']/
    refute toml =~ ~r/(SECRET|PASSWORD|TOKEN|SMTP_USERNAME|EDITORS_YAML)\s*=/i

    # Every variable production reads from the environment is documented by name.
    runtime = File.read!("config/runtime.exs")

    names =
      Regex.scan(~r/System\.(?:fetch_env!|get_env)\("([A-Z_]+)"/, runtime,
        capture: :all_but_first
      )
      |> List.flatten()
      |> Enum.uniq()

    assert "SECRET_KEY_BASE" in names
    assert "FGTIDA_EDITORS_YAML" in names
    doc = File.read!("docs/deploy.md")
    for n <- names, do: assert(doc =~ "`#{n}`", "docs/deploy.md does not name #{n}")

    # One machine: the first deploy turns off Fly's default second machine.
    assert doc =~ "--ha=false"
  end

  @tag isc: 204
  test "ISC-204 the editor list can come from a secret; a malformed one is refused at start" do
    Application.delete_env(:fgtida_terminology, :editors_file)
    Application.put_env(:fgtida_terminology, :editors_yaml, @list)
    assert %{name: "Cy Editor"} = Editors.find(@cy)
    assert Editors.check!() == :ok

    Application.put_env(:fgtida_terminology, :editors_yaml, "- name: [unclosed")
    assert_raise RuntimeError, ~r/FGTIDA_EDITORS_YAML/, fn -> Editors.check!() end

    Application.put_env(:fgtida_terminology, :editors_yaml, "just a string")
    assert_raise RuntimeError, ~r/FGTIDA_EDITORS_YAML/, fn -> Editors.check!() end

    # The secret's text never appears in the error.
    e = assert_raise RuntimeError, fn -> Editors.check!() end
    refute Exception.message(e) =~ "just a string"
  end
end
