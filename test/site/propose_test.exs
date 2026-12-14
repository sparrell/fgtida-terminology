defmodule FgtidaTerminologyWeb.ProposeTest do
  # Not async: points the app at a temporary editor list and a fake `gh`.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import FgtidaTerminology.TermsFixtures, only: [tmp_dir: 1]
  alias FgtidaTerminology.{Catalog, Proposals}
  alias FgtidaTerminology.Terms.{TermYaml, YamlSafe}

  # Built from parts so no literal address is in a tracked file (ISC-8).
  @ada "ada" <> "@" <> "example.test"

  @list """
  - name: Ada Editor
    email: #{@ada}
    organization: Example Org
    role: proposer
  """

  setup do
    FgtidaTerminology.ProposalGuard.reset()
    dir = tmp_dir("propose")
    file = Path.join(dir, "editors.yaml")
    File.write!(file, @list)
    old = Application.get_env(:fgtida_terminology, :editors_file)
    old_gh = Application.get_env(:fgtida_terminology, :gh_runner)
    Application.put_env(:fgtida_terminology, :editors_file, file)
    test_pid = self()

    # A fake gh: records every call and answers like GitHub would.
    Application.put_env(:fgtida_terminology, :gh_runner, fn args ->
      send(test_pid, {:gh, args})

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

    on_exit(fn ->
      for {k, v} <- [editors_file: old, gh_runner: old_gh] do
        if v,
          do: Application.put_env(:fgtida_terminology, k, v),
          else: Application.delete_env(:fgtida_terminology, k)
      end
    end)

    :ok
  end

  defp signed_in(conn),
    do:
      init_test_session(
        conn,
        FgtidaTerminologyWeb.CurrentEditor.session_for(@ada, System.system_time(:second))
      )

  defp editor, do: %{name: "Ada Editor", organization: "Example Org", email: @ada}

  defp params(over \\ %{}) do
    Map.merge(
      %{"term" => "Zebra trust", "text" => "A trust that has stripes.", "source" => "new"},
      over
    )
  end

  defp drain do
    receive do
      {:gh, args} -> [args | drain()]
    after
      0 -> []
    end
  end

  @tag isc: 158
  test "ISC-158 the ladder has maintainer-approved between contributed and wg0" do
    {:ok, g} = YamlSafe.load_file("data/fgtida/group.yaml")
    assert g["ladder"] == ["contributed", "maintainer-approved", "wg0", "fg"]
  end

  @tag isc: 159
  test "ISC-159 /propose is for signed-in editors; the form has its fields", %{conn: conn} do
    assert redirected_to(get(conn, ~p"/propose")) == "/signin"
    assert redirected_to(post(conn, ~p"/propose", %{"proposal" => params()})) == "/signin"
    assert drain() == []

    html = conn |> signed_in() |> get(~p"/propose") |> html_response(200)
    assert html =~ "Contribute term[src]:definition"

    for name <- ~w(term text source clause note),
        do: assert(html =~ ~s(name="proposal[#{name}]"))

    # existing terms are offered, and the sources include new and bibliography keys
    assert html =~ ~s(<option value="trust anchor")
    assert html =~ ~s(<option value="new")
    assert html =~ ~s(value="b-ITU-T X.509")
  end

  @tag isc: 160
  test "ISC-160 a proposal is one attributed entry; the rest of the file is unchanged" do
    # The writer re-encodes every committed term file byte for byte.
    for f <- Path.wildcard("data/fgtida/terms/*.yaml") do
      {:ok, t} = YamlSafe.load_file(f)
      assert TermYaml.encode(t) == File.read!(f), "#{f} does not round-trip"
    end

    c = Catalog.get()
    path = "data/fgtida/terms/trust-anchor.yaml"
    before = File.read!(path)
    today = ~D[2026-12-04]

    {:ok, p} =
      Proposals.build(
        params(%{"term" => "Trust Anchor", "source" => "b-ITU-T X.509", "clause" => "3.9"}),
        editor(),
        c,
        before,
        today
      )

    assert p.slug == "trust-anchor" and p.path == path
    assert String.starts_with?(p.content, before |> String.trim_trailing())
    {:ok, t} = YamlSafe.load_string(p.content)
    e = List.last(t["entries"])
    assert e["id"] == p.entry_id and e["id"] =~ ~r/^trust-anchor-site-20261204-\d+$/
    assert e["status"] == "contributed" and e["origin"] == "b-ITU-T X.509"
    assert e["clause"] == "3.9"

    assert e["attributions"] == [
             %{
               "contributor" => "Ada Editor",
               "organization" => "Example Org",
               "date" => "2026-12-04",
               "contribution" => "site proposal"
             }
           ]

    assert [%{"status" => "contributed", "date" => "2026-12-04", "by" => "site proposal"}] =
             e["status_history"]

    # a new term gets its own file
    {:ok, n} = Proposals.build(params(), editor(), c, nil, today)
    assert n.slug == "zebra-trust" and n.path == "data/fgtida/terms/zebra-trust.yaml"
    {:ok, nt} = YamlSafe.load_string(n.content)
    assert nt["term"] == "Zebra trust" and length(nt["entries"]) == 1
  end

  @tag isc: 161
  test "ISC-161 an invalid proposal is refused with its reason and opens nothing", %{
    conn: conn
  } do
    c = Catalog.get()

    for {over, reason} <- [
          {%{"text" => "  "}, "definition"},
          {%{"source" => "b-NOT A KEY"}, "source"},
          {%{"text" => String.duplicate("a", 5001)}, "5000"},
          {%{"term" => "123 !!"}, "term"}
        ] do
      assert {:error, msgs} = Proposals.build(params(over), editor(), c, nil, ~D[2026-12-04])
      assert Enum.any?(msgs, &(&1 =~ reason)), "#{inspect(over)} → #{inspect(msgs)}"

      html =
        conn
        |> signed_in()
        |> post(~p"/propose", %{"proposal" => params(over)})
        |> html_response(422)

      assert html =~ "Not sent"
    end

    refute Enum.any?(drain(), &match?(["pr" | _], &1))
  end

  @tag isc: 162
  test "ISC-162 a valid proposal opens one labelled pull request with the contributor", %{
    conn: conn
  } do
    html =
      conn
      |> signed_in()
      |> post(~p"/propose", %{"proposal" => params()})
      |> html_response(200)

    assert html =~ "https://github.com/o/r/pull/7"
    calls = drain()
    assert Enum.all?(calls, fn a -> is_list(a) and Enum.all?(a, &is_binary/1) end)

    [pr] = for ["pr", "create" | rest] <- calls, do: rest
    flag = fn name -> pr |> Enum.drop_while(&(&1 != name)) |> Enum.at(1) end
    assert flag.("--base") == "main"
    assert flag.("--label") == "site-proposal"
    assert flag.("--head") =~ ~r/^site-proposal\/zebra-trust-site-\d{8}-\d+$/
    body = flag.("--body")
    assert body =~ "Ada Editor" and body =~ "Example Org"
    # list lines start at column 0, so the markdown stays a list (no stray indent)
    assert body =~ "\n- Term: Zebra trust\n- Contributor: Ada Editor"
    assert body =~ ~r/site-proposal-entries: zebra-trust-site-\d{8}-\d+/

    # the branch is made from main, the file written on that branch, never with -F (file reads)
    assert Enum.any?(calls, &(&1 |> Enum.join(" ") =~ "git/refs"))
    put = Enum.find(calls, &("PUT" in &1))
    assert Enum.any?(put, &(&1 =~ ~r/^branch=site-proposal\//))
    refute Enum.any?(calls, &("-F" in &1))
  end

  @tag isc: 163
  test "ISC-163 approve_merged flips only listed merged entries, once" do
    dir = tmp_dir("approve")
    File.cp_r!("data/fgtida", dir)
    a = Path.join(dir, "terms/trust-anchor.yaml")
    b = Path.join(dir, "terms/agent-client.yaml")
    other_before = File.read!(b)
    {:ok, t} = YamlSafe.load_file(a)
    [first, second | _] = for e <- t["entries"], do: e["id"]

    prs =
      JSON.encode!([
        %{
          "number" => 12,
          "mergedAt" => "2026-12-05T10:00:00Z",
          "body" => "x\n<!-- site-proposal-entries: #{first} -->",
          "files" => [%{"path" => "data/fgtida/terms/trust-anchor.yaml"}]
        },
        %{
          "number" => 13,
          "mergedAt" => nil,
          "body" => "<!-- site-proposal-entries: #{second} -->"
        }
      ])

    gh = fn ["pr", "list" | rest] ->
      assert "merged" in rest and "site-proposal" in rest
      {prs, 0}
    end

    assert {:ok, [{^first, 12}]} = Proposals.approve_merged(dir, gh: gh)
    {:ok, t2} = YamlSafe.load_file(a)
    [e1, e2 | _] = t2["entries"]
    assert e1["status"] == "maintainer-approved"

    assert List.last(e1["status_history"]) == %{
             "status" => "maintainer-approved",
             "date" => "2026-12-05",
             "by" => "pull request #12"
           }

    assert e2["status"] == "contributed"
    assert File.read!(b) == other_before
    after_once = File.read!(a)
    assert {:ok, []} = Proposals.approve_merged(dir, gh: gh)
    assert File.read!(a) == after_once
    assert FgtidaTerminology.Terms.Validator.validate_dir(dir) == []
  end

  @tag isc: 164
  test "ISC-164 the proposing how-to describes the built process", %{conn: conn} do
    html = conn |> get(~p"/howto/proposing-terms") |> html_response(200)
    assert html =~ "WG0 has not agreed"
    assert html =~ "WG0 is then asked to agree"
    assert html =~ "mix terms.approve_merged"
    assert html =~ ~s(href="/propose")
    refute html =~ "planned"
  end

  @tag isc: 311
  test "ISC-311 the form has an Abbreviation field; a proposal writes it and the PR names it",
       %{conn: conn} do
    html = conn |> signed_in() |> get(~p"/propose") |> html_response(200)
    assert html =~ ~s(name="proposal[abbreviation]")

    c = Catalog.get()

    {:ok, n} =
      Proposals.build(params(%{"abbreviation" => " ZT "}), editor(), c, nil, ~D[2026-12-04])

    {:ok, nt} = YamlSafe.load_string(n.content)
    assert nt["abbreviation"] == "ZT"

    # an existing term without one gets it, and its file is otherwise unchanged
    path = "data/fgtida/terms/trust-anchor.yaml"
    before = File.read!(path)
    refute before =~ "abbreviation:"

    {:ok, p} =
      Proposals.build(
        params(%{"term" => "trust anchor", "abbreviation" => "TA"}),
        editor(),
        c,
        before,
        ~D[2026-12-04]
      )

    {:ok, t} = YamlSafe.load_string(p.content)
    assert t["abbreviation"] == "TA"
    {:ok, b} = YamlSafe.load_string(before)
    assert Map.delete(t, "abbreviation") |> Map.update!("entries", &Enum.drop(&1, -1)) == b

    conn
    |> signed_in()
    |> post(~p"/propose", %{"proposal" => params(%{"abbreviation" => "ZT"})})
    |> html_response(200)

    [pr] = for ["pr", "create" | rest] <- drain(), do: rest
    body = pr |> Enum.drop_while(&(&1 != "--body")) |> Enum.at(1)
    assert body =~ "Abbreviation: ZT"
  end

  @tag isc: 312
  test "ISC-312 a bad or clashing abbreviation is refused; the same one is accepted", %{
    conn: conn
  } do
    c = Catalog.get()
    ai = File.read!("data/fgtida/terms/artificial-intelligence.yaml")
    ai_params = fn a -> params(%{"term" => "artificial intelligence", "abbreviation" => a}) end

    for {p, cur, reason} <- [
          {params(%{"abbreviation" => String.duplicate("A", 41)}), nil, "40"},
          {params(%{"abbreviation" => "A\nB"}), nil, "one line"},
          {ai_params.("ARTI"), ai, "already has"}
        ] do
      assert {:error, msgs} = Proposals.build(p, editor(), c, cur, ~D[2026-12-04])
      assert Enum.any?(msgs, &(&1 =~ reason)), inspect(msgs)
    end

    {:ok, same} = Proposals.build(ai_params.("AI"), editor(), c, ai, ~D[2026-12-04])
    {:ok, t} = YamlSafe.load_string(same.content)
    assert t["abbreviation"] == "AI"

    html =
      conn
      |> signed_in()
      |> post(~p"/propose", %{
        "proposal" => params(%{"abbreviation" => String.duplicate("A", 41)})
      })
      |> html_response(422)

    assert html =~ "Not sent"
    assert drain() |> Enum.filter(&match?(["pr" | _], &1)) == []
  end

  @tag isc: 313
  test "ISC-313 the proposing how-to explains the Abbreviation field", %{conn: conn} do
    t = conn |> get(~p"/howto/proposing-terms") |> html_response(200)
    assert t =~ "Abbreviation"
  end

  @tag isc: 314
  test "ISC-314 the PR body carries the definition text, source, clause and note", %{conn: conn} do
    text = "A trust that has stripes.\nIt has a second line."

    conn
    |> signed_in()
    |> post(~p"/propose", %{
      "proposal" =>
        params(%{
          "text" => text,
          "source" => "b-ITU-T X.1252",
          "clause" => "6.76",
          "note" => "Based on Y.2720."
        })
    })
    |> html_response(200)

    [pr] = for ["pr", "create" | rest] <- drain(), do: rest
    body = pr |> Enum.drop_while(&(&1 != "--body")) |> Enum.at(1)
    [marker, rest] = String.split(body, "\n", parts: 2)
    assert marker =~ "site-proposal-entries"
    assert rest =~ "> A trust that has stripes.\n> It has a second line."
    assert rest =~ "Source: [b-ITU-T X.1252, 6.76]"
    assert rest =~ "Note: Based on Y.2720."

    conn |> signed_in() |> post(~p"/propose", %{"proposal" => params()}) |> html_response(200)
    [pr] = for ["pr", "create" | rest] <- drain(), do: rest
    body = pr |> Enum.drop_while(&(&1 != "--body")) |> Enum.at(1)
    assert body =~ "Source: [new]"
    refute body =~ "Note:"
  end

  defp pr_creates(calls), do: for(["pr", "create" | _] <- calls, do: 1) |> length()

  # Wraps the fake gh so `pr create` is slow (or fails), as GitHub can be.
  defp slow_gh(opts) do
    inner = Process.get(:base_gh) || Application.get_env(:fgtida_terminology, :gh_runner)
    Process.put(:base_gh, inner)
    test_pid = self()

    Application.put_env(:fgtida_terminology, :gh_runner, fn
      ["pr", "create" | _] = args ->
        Process.sleep(Keyword.get(opts, :ms, 0))
        if opts[:fail], do: send(test_pid, {:gh, args}) && {"boom", 1}, else: inner.(args)

      args ->
        inner.(args)
    end)
  end

  @tag isc: 324
  test "ISC-324 the same proposal sent again opens no second pull request", %{conn: conn} do
    conn = signed_in(conn)
    a = conn |> post(~p"/propose", %{"proposal" => params()}) |> html_response(200)
    b = conn |> post(~p"/propose", %{"proposal" => params()}) |> html_response(200)
    assert a =~ "https://github.com/o/r/pull/7" and b =~ "https://github.com/o/r/pull/7"
    assert pr_creates(drain()) == 1

    # Four at once, as a quadruple click arrives while the first is still being sent.
    slow_gh(ms: 400)
    p2 = params(%{"text" => "A trust sent four times."})

    results =
      1..4
      |> Enum.map(fn _ -> Task.async(fn -> post(conn, ~p"/propose", %{"proposal" => p2}) end) end)
      |> Enum.map(&Task.await(&1, 10_000))

    assert Enum.all?(results, &(html_response(&1, 200) =~ "https://github.com/o/r/pull/7"))
    assert pr_creates(drain()) == 1
  end

  @tag isc: 325
  test "ISC-325 a failed send can be retried; other proposals and editors are not held", %{
    conn: conn
  } do
    conn = signed_in(conn)
    slow_gh(fail: true)
    assert conn |> post(~p"/propose", %{"proposal" => params()}) |> html_response(422)
    assert pr_creates(drain()) == 1

    slow_gh([])

    assert conn |> post(~p"/propose", %{"proposal" => params()}) |> html_response(200)
    assert pr_creates(drain()) == 1

    # A different proposal goes through.
    assert conn
           |> post(~p"/propose", %{"proposal" => params(%{"text" => "Another text."})})
           |> html_response(200)

    assert pr_creates(drain()) == 1

    # The same proposal from another editor has its own key.
    p = %{term: "t", text: "x", source: "new", clause: nil, abbreviation: nil, note: ""}
    other = %{name: "Bo", organization: "O", email: "bo" <> "@" <> "example.test"}

    refute FgtidaTerminology.ProposalGuard.key(editor(), p) ==
             FgtidaTerminology.ProposalGuard.key(other, p)
  end

  @tag isc: 326
  test "ISC-326 the form button disables itself on the first submit", %{conn: conn} do
    html = conn |> signed_in() |> get(~p"/propose") |> html_response(200)
    assert html =~ ~s(id="propose-submit")
    js = File.read!("assets/js/app.js")
    assert js =~ ~s(form.id !== "propose-form") and js =~ "b.disabled = true"
    assert js =~ "if (form.dataset.sent) { e.preventDefault(); return }"
  end
end
