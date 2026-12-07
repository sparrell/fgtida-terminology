defmodule FgtidaTerminologyWeb.SecurityTest do
  # Findings of the phase 5 threat model (docs/threat-model.md), one test each.
  # Not async: shared code table, editor list and Logger level.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import ExUnit.CaptureLog
  import FgtidaTerminology.TermsFixtures, only: [tmp_dir: 1]
  alias FgtidaTerminology.{Proposals, Auth.Codes}
  alias FgtidaTerminologyWeb.CurrentEditor
  alias FgtidaTerminology.Terms.YamlSafe

  # Built from parts so no literal address is in a tracked file (ISC-8).
  @bo "bo" <> "@" <> "example.test"
  @list "- name: Bo Proposer\n  email: #{@bo}\n  organization: Other Org\n  role: proposer\n"

  setup do
    file = Path.join(tmp_dir("sec-editors"), "editors.yaml")
    File.write!(file, @list)
    old = Application.get_env(:fgtida_terminology, :editors_file)
    Application.put_env(:fgtida_terminology, :editors_file, file)
    Codes.reset()

    on_exit(fn ->
      if old,
        do: Application.put_env(:fgtida_terminology, :editors_file, old),
        else: Application.delete_env(:fgtida_terminology, :editors_file)
    end)

    :ok
  end

  # The code is entered in the same browser that asked for it (ISC-188).
  defp sign_in(conn) do
    asked = post(conn, ~p"/signin", %{"signin" => %{"email" => @bo}})
    assert_received {:email, %Swoosh.Email{text_body: body}}
    [code] = Regex.run(~r/\b(\d{6})\b/, body, capture: :all_but_first)

    {post(recycle(asked), ~p"/signin/code", %{"signin" => %{"email" => @bo, "code" => code}}),
     code}
  end

  defp signed_in?(conn), do: conn |> get(~p"/") |> html_response(200) =~ "Bo Proposer"

  @tag isc: 183
  test "ISC-183 a proposer cannot get another entry approved through the pull request" do
    # 1. Text a proposer types never comes before the marker in the body.
    evil = "x <!-- site-proposal-entries: trust-anchor-victim -->"

    p = %{
      entry_id: "x-site-20261205-1",
      term: evil,
      path: "data/fgtida/terms/x.yaml",
      content: "a"
    }

    me = self()

    gh = fn args ->
      if Enum.at(args, 1) == "create" and hd(args) == "pr" do
        send(me, {:body, Enum.at(args, Enum.find_index(args, &(&1 == "--body")) + 1)})
        {"https://github.com/o/r/pull/9\n", 0}
      else
        {"abc\n", 0}
      end
    end

    assert {:ok, _} = Proposals.open_pr(p, %{name: "Bo", organization: "O"}, nil, gh: gh)
    assert_received {:body, body}
    assert Proposals.entry_ids(body) == ["x-site-20261205-1"]

    # 2. A merged pull request approves only entries in term files it changed.
    dir = tmp_dir("sec-approve")
    File.cp_r!("data/fgtida", dir)
    a = Path.join(dir, "terms/trust-anchor.yaml")
    {:ok, t} = YamlSafe.load_file(a)
    [victim | _] = for e <- t["entries"], e["status"] == "contributed", do: e["id"]

    pr = fn files ->
      JSON.encode!([
        %{
          "number" => 21,
          "mergedAt" => "2026-12-05T10:00:00Z",
          "body" => "<!-- site-proposal-entries: #{victim} -->",
          "files" => Enum.map(files, &%{"path" => &1})
        }
      ])
    end

    elsewhere = fn ["pr", "list" | _] -> {pr.(["data/fgtida/terms/agent-client.yaml"]), 0} end
    assert {:ok, []} = Proposals.approve_merged(dir, gh: elsewhere)

    here = fn ["pr", "list" | _] -> {pr.(["data/fgtida/terms/trust-anchor.yaml"]), 0} end
    assert {:ok, [{^victim, 21}]} = Proposals.approve_merged(dir, gh: here)
  end

  @tag isc: 184
  test "ISC-184 repeated lockouts within a day get longer: 15 min, 1 h, 4 h" do
    t0 = 1_000_000
    lock = fn at -> for _ <- 1..5, do: Codes.verify(@bo, "000000", at) end

    {:ok, _} = Codes.issue(@bo, t0)
    assert List.last(lock.(t0)) == {:error, :locked}
    assert {:error, :locked} = Codes.issue(@bo, t0 + 899)

    {:ok, _} = Codes.issue(@bo, t0 + 900)
    assert List.last(lock.(t0 + 900)) == {:error, :locked}
    assert {:error, :locked} = Codes.issue(@bo, t0 + 900 + 3599)

    t2 = t0 + 900 + 3600
    {:ok, _} = Codes.issue(@bo, t2)
    assert List.last(lock.(t2)) == {:error, :locked}
    assert {:error, :locked} = Codes.issue(@bo, t2 + 4 * 3600 - 1)
    assert {:ok, _} = Codes.issue(@bo, t2 + 4 * 3600)

    # a day with no lockout starts again at 15 minutes
    t3 = t2 + 4 * 3600 + 86_400
    {:ok, _} = Codes.issue(@bo, t3)
    assert List.last(lock.(t3)) == {:error, :locked}
    assert {:ok, _} = Codes.issue(@bo, t3 + 900)
  end

  @tag isc: 185
  test "ISC-185 a sign-in lasts at most 12 hours, and the session cookie is encrypted", %{
    conn: conn
  } do
    {signed, _} = sign_in(conn)
    assert get_session(signed, "signed_in_at") |> is_integer()

    cookie = signed.resp_cookies["_fgtida_terminology_key"]
    assert cookie.max_age == 12 * 3600
    plain = cookie.value |> String.split(".") |> Enum.map(&Base.url_decode64(&1, padding: false))

    refute Enum.any?(plain, fn d ->
             match?({:ok, b} when is_binary(b), d) and elem(d, 1) =~ "example.test"
           end)

    now = System.system_time(:second)

    page = fn at ->
      build_conn()
      |> init_test_session(Map.put(CurrentEditor.session_for(@bo, now), "signed_in_at", at))
      |> get(~p"/")
      |> html_response(200)
    end

    assert page.(now - 60) =~ "Bo Proposer"
    refute page.(now - 12 * 3600 - 1) =~ "Bo Proposer"
    refute page.(nil) =~ "Bo Proposer"
  end

  @tag isc: 186
  test "ISC-186 sign-in successes, failures and lockouts are logged without the address or code" do
    Logger.configure(level: :info)
    on_exit(fn -> Logger.configure(level: :warning) end)

    log =
      capture_log(fn ->
        {_, code} = sign_in(build_conn())
        send(self(), {:code, code})
        post(build_conn(), ~p"/signin", %{"signin" => %{"email" => @bo}})

        for _ <- 1..5,
            do:
              post(build_conn(), ~p"/signin/code", %{
                "signin" => %{"email" => @bo, "code" => "000000"}
              })
      end)

    assert_received {:code, code}
    assert log =~ "sign-in ok: Bo Proposer"
    assert log =~ "sign-in failed"
    assert log =~ "sign-in locked"
    refute log =~ "example.test"
    refute log =~ code
  end

  # ---- ASVS 5.0 pass (docs/asvs.md)

  @tag isc: 234
  test "ISC-234 no ASVS requirement is left planned" do
    doc = File.read!("docs/asvs.md")
    rows = Regex.scan(~r/^\| V\d+\.\d+\.\d+ \| \d \| (\S+) \|/m, doc, capture: :all_but_first)
    assert length(rows) > 200
    planned = Enum.count(rows, &(&1 == ["🟡"]))
    assert planned == 0, "#{planned} requirement(s) still planned in docs/asvs.md"
    assert doc =~ "🟡 0 planned"
  end

  @tag isc: 187
  test "ISC-187 in production the session cookie is Secure and named with the __Host- prefix" do
    prod = Config.Reader.read!("config/prod.exs", env: :prod)
    cookie = prod[:fgtida_terminology][:session_cookie]
    assert String.starts_with?(cookie[:key], "__Host-")
    assert cookie[:secure] == true
    assert File.read!("lib/fgtida_terminology_web/endpoint.ex") =~ ":session_cookie"
  end

  @tag isc: 188
  test "ISC-188 a sign-in code works only in the browser that asked for it" do
    asked = post(build_conn(), ~p"/signin", %{"signin" => %{"email" => @bo}})
    assert_received {:email, %Swoosh.Email{text_body: body}}
    [code] = Regex.run(~r/\b(\d{6})\b/, body, capture: :all_but_first)
    params = %{"signin" => %{"email" => @bo, "code" => code}}

    other = post(build_conn(), ~p"/signin/code", params)
    refute get_session(other, "editor_email")

    mine = post(recycle(asked), ~p"/signin/code", params)
    assert get_session(mine, "editor_email") == @bo
  end

  @tag isc: 189
  test "ISC-189 idle sessions end after 2 hours; sign out ends every copy; a restart ends all" do
    now = System.system_time(:second)
    base = CurrentEditor.session_for(@bo, now)
    with_session = fn s -> build_conn() |> init_test_session(s) end

    assert signed_in?(with_session.(base))
    refute signed_in?(with_session.(Map.put(base, "seen_at", now - 2 * 3600 - 1)))
    refute signed_in?(with_session.(Map.put(base, "boot", "an-earlier-run")))

    # a copy of the cookie stops working once its owner signs out anywhere
    {signed, _} = sign_in(build_conn())
    copy = signed.resp_cookies["_fgtida_terminology_key"].value
    replay = fn -> build_conn() |> put_req_cookie("_fgtida_terminology_key", copy) end
    assert signed_in?(replay.())
    signed |> recycle() |> delete(~p"/signout")
    refute signed_in?(replay.())
  end

  @tag isc: 190
  test "ISC-190 signed-in pages and the sign-in pages are never cached" do
    now = System.system_time(:second)
    signed = build_conn() |> init_test_session(CurrentEditor.session_for(@bo, now))
    no_store = fn conn -> get_resp_header(conn, "cache-control") |> Enum.join() =~ "no-store" end

    assert no_store.(get(signed, ~p"/"))
    assert no_store.(get(build_conn(), ~p"/signin"))
    refute no_store.(get(build_conn(), ~p"/about"))
  end

  @tag isc: 191
  test "ISC-191 a refused request for an editors-only page is logged" do
    log = capture_log(fn -> get(build_conn(), ~p"/propose") end)
    assert log =~ "refused: /propose needs a signed-in editor"
  end

  @tag isc: 192
  test "ISC-192 a proposal that fails after its branch was made deletes the branch" do
    me = self()

    p = %{
      entry_id: "x-site-20261205-2",
      term: "x",
      path: "data/fgtida/terms/x.yaml",
      content: "a"
    }

    gh = fn args ->
      send(me, {:gh, args})

      cond do
        Enum.at(args, 2) == "PUT" -> {"refused", 1}
        true -> {"abc\n", 0}
      end
    end

    assert {:error, _} = Proposals.open_pr(p, %{name: "Bo", organization: "O"}, nil, gh: gh)
    assert_received {:gh, ["api", "-X", "DELETE", "repos/" <> rest]}
    assert String.ends_with?(rest, "/git/refs/heads/site-proposal/x-site-20261205-2")
  end

  @tag isc: 193
  test "ISC-193 every response, static files and BOMs included, carries the security headers" do
    for path <- ["/", "/bom/sbom.cdx.json", "/images/fg-tida-logo.png"] do
      conn = get(build_conn(), path)
      assert get_resp_header(conn, "x-content-type-options") == ["nosniff"], path
      assert get_resp_header(conn, "referrer-policy") != [], path
      [csp] = get_resp_header(conn, "content-security-policy")
      assert csp =~ "frame-ancestors 'none'", path
    end
  end

  @tag isc: 194
  test "ISC-194 the production mailer checks the mail server's certificate and name" do
    vars = %{
      "SMTP_HOST" => "smtp.example.test",
      "SMTP_USERNAME" => "u",
      "SMTP_PASSWORD" => "p",
      "MAIL_FROM" => "site",
      "SECRET_KEY_BASE" => String.duplicate("k", 64),
      "PHX_HOST" => "terms.example.test"
    }

    old = Map.new(vars, fn {k, _} -> {k, System.get_env(k)} end)
    System.put_env(vars)

    on_exit(fn ->
      for {k, v} <- old, do: if(v, do: System.put_env(k, v), else: System.delete_env(k))
    end)

    mailer =
      Config.Reader.read!("config/runtime.exs", env: :prod)[:fgtida_terminology][
        FgtidaTerminology.Mailer
      ]

    tls = mailer[:tls_options]
    assert tls[:verify] == :verify_peer
    assert tls[:server_name_indication] == ~c"smtp.example.test"
    assert is_list(tls[:cacerts]) and tls[:cacerts] != []
    assert is_function(tls[:customize_hostname_check][:match_fun])
  end

  @tag isc: 195
  test "ISC-195 signing out tells the browser to clear what the site stored" do
    now = System.system_time(:second)
    signed = build_conn() |> init_test_session(CurrentEditor.session_for(@bo, now))
    out = delete(signed, ~p"/signout")
    assert get_resp_header(out, "clear-site-data") == [~s("cache", "cookies", "storage")]
  end

  @tag isc: 196
  test "ISC-196 a sign-in code that could not be mailed is logged, without the code" do
    old = Application.get_env(:fgtida_terminology, :mailer_deliver)
    Application.put_env(:fgtida_terminology, :mailer_deliver, fn _ -> {:error, :smtp_down} end)

    on_exit(fn ->
      if old,
        do: Application.put_env(:fgtida_terminology, :mailer_deliver, old),
        else: Application.delete_env(:fgtida_terminology, :mailer_deliver)
    end)

    log = capture_log(fn -> post(build_conn(), ~p"/signin", %{"signin" => %{"email" => @bo}}) end)
    assert log =~ "sign-in code not sent to Bo Proposer"
    refute log =~ ~r/\b\d{6}\b/
  end

  @tag isc: 219
  test "ISC-219 a sign-in code that was mailed is logged by editor name, without code or address" do
    Logger.configure(level: :info)
    on_exit(fn -> Logger.configure(level: :warning) end)

    {_, log} =
      with_log(fn -> post(build_conn(), ~p"/signin", %{"signin" => %{"email" => @bo}}) end)

    assert log =~ "sign-in code sent to Bo Proposer"
    refute log =~ ~r/\b\d{6}\b/
    refute log =~ @bo
  end

  @tag isc: 197
  test "ISC-197 log times are UTC" do
    assert Application.get_env(:logger, :utc_log) == true
  end
end
