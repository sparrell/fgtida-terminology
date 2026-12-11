defmodule FgtidaTerminologyWeb.WhatsNewTest do
  # F23 (issue 22): What's new on the home page, newest release first.
  use FgtidaTerminologyWeb.ConnCase, async: true

  alias FgtidaTerminology.WhatsNew
  alias FgtidaTerminologyWeb.HowtoHTML

  defp doc(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()
  defp text(d, sel), do: LazyHTML.query(d, sel) |> LazyHTML.text() |> String.replace(~r/\s+/, " ")

  @tag isc: 301
  test "ISC-301 the home page lists every release, newest first, with issue and how-to links",
       %{conn: conn} do
    d = doc(conn, ~p"/")
    assert text(d, "#whats-new h2") =~ "What's new"
    rows = LazyHTML.query(d, "#whats-new li")
    assert Enum.count(rows) == length(WhatsNew.entries())

    for {e, i} <- Enum.with_index(WhatsNew.entries()) do
      row = LazyHTML.query(d, "#whats-new li:nth-child(#{i + 1})")
      t = row |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
      assert t =~ "v" <> e.version and t =~ e.date and t =~ e.summary
      hrefs = LazyHTML.query(row, "a") |> LazyHTML.attribute("href")

      if e.issue,
        do: assert("https://github.com/sparrell/fgtida-terminology/issues/#{e.issue}" in hrefs),
        else: refute(Enum.any?(hrefs, &(&1 =~ "/issues/")))

      if e.howto,
        do: assert("/howto/#{e.howto}" in hrefs),
        else: refute(Enum.any?(hrefs, &(&1 =~ "/howto/")))
    end

    assert hd(WhatsNew.entries()).version == Mix.Project.config()[:version]
  end

  @tag isc: 301
  test "ISC-301 the multilingual release links issue 9 and its how-to" do
    e = Enum.find(WhatsNew.entries(), &(&1.version == "0.15.0"))
    assert e.issue == 9 and e.howto == "multilingual"
  end

  @tag isc: 302
  test "ISC-302 no line names a person" do
    raw = File.read!("data/whatsnew.yaml")

    for name <- ~w(Siefollah Aslani Eshaan Pierre Rimma Miroslav Duncan Sparrell),
        do: refute(raw =~ name)

    for e <- WhatsNew.entries(),
        do: assert(Map.keys(e) |> Enum.sort() == ~w(date howto issue summary version)a)
  end

  @tag isc: 303
  test "ISC-303 how-to slugs exist, issues are whole numbers, versions descend" do
    slugs = Enum.map(HowtoHTML.pages(), & &1.slug)
    es = WhatsNew.entries()

    for e <- es do
      assert is_nil(e.howto) or e.howto in slugs, "unknown how-to #{inspect(e.howto)}"
      assert is_nil(e.issue) or (is_integer(e.issue) and e.issue > 0)
      assert e.date =~ ~r/\A\d{4}-\d{2}-\d{2}\z/
      assert is_binary(e.summary) and e.summary != ""
    end

    versions = Enum.map(es, &Version.parse!(&1.version))
    assert versions == Enum.sort(versions, {:desc, Version})
  end

  @tag isc: 303
  test "ISC-303 a malformed file is refused" do
    assert {:error, _} =
             WhatsNew.parse([
               %{
                 "version" => "0.1.0",
                 "date" => "2026-12-01",
                 "summary" => "x",
                 "howto" => "no-such-page"
               }
             ])

    assert {:error, _} =
             WhatsNew.parse([
               %{
                 "version" => "0.1.0",
                 "date" => "2026-12-01",
                 "summary" => "x",
                 "issue" => "nine"
               }
             ])

    assert {:error, _} =
             WhatsNew.parse([
               %{"version" => "0.1.0", "date" => "2026-12-01", "summary" => "a"},
               %{"version" => "0.2.0", "date" => "2026-12-02", "summary" => "b"}
             ])

    assert {:error, _} =
             WhatsNew.parse([
               %{
                 "version" => "0.1.0",
                 "date" => "2026-12-01",
                 "summary" => "x",
                 "who" => "A Person"
               }
             ])

    assert {:ok, [_]} =
             WhatsNew.parse([
               %{"version" => "0.1.0", "date" => "2026-12-01", "summary" => "x", "issue" => 3}
             ])
  end

  @tag isc: 304
  test "ISC-304 the multilingual how-to explains the pointers", %{conn: conn} do
    t = doc(conn, ~p"/howto/multilingual") |> text("main")
    for f <- ~w(lang label link source), do: assert(t =~ f)
    assert t =~ "ITU" and t =~ "contribution"
    assert t =~ "other languages can be added"
    refute t =~ "never comes from AI"
    assert t =~ "pull request"
    assert t =~ "Technical Report" and t =~ "Technical Specification"
    assert "multilingual" in Enum.map(HowtoHTML.pages(), & &1.slug)
  end

  @tag isc: 306
  test "ISC-306 no user-facing What's new or how-to text calls it a translation tag", %{
    conn: conn
  } do
    refute File.read!("data/whatsnew.yaml") =~ ~r/translation/i
    refute "translations" in Enum.map(HowtoHTML.pages(), & &1.slug)
    assert conn |> get("/howto/translations") |> response(404)
  end

  @tag isc: 309
  test "ISC-309 a release can have several lines, one per issue" do
    lines = Enum.filter(WhatsNew.entries(), &(&1.version == "0.14.3"))
    assert length(lines) > 1

    assert {:ok, [_, _]} =
             WhatsNew.parse([
               %{"version" => "0.2.0", "date" => "2026-12-02", "summary" => "a", "issue" => 1},
               %{"version" => "0.2.0", "date" => "2026-12-02", "summary" => "b", "issue" => 2}
             ])
  end

  @tag isc: 310
  test "ISC-310 the list goes back to v0.14.2 and names the v0.14.3 issues" do
    es = WhatsNew.entries()
    assert List.last(es).version == "0.14.2"
    issues = for e <- es, e.version == "0.14.3", e.issue, do: e.issue
    assert Enum.sort(issues) == [4, 6, 7, 10, 11, 12, 13]
    summaries = for e <- es, e.version == "0.14.3", do: e.summary
    assert Enum.any?(summaries, &(&1 =~ "Security")) and Enum.any?(summaries, &(&1 =~ "Sign-in"))
  end

  @tag isc: 317
  test "ISC-317 the multilingual how-to names the contributor field", %{conn: conn} do
    t = doc(conn, ~p"/howto/multilingual") |> text("main")
    assert t =~ "contributor"
    assert t =~ ~r/contributor: \S/
  end

  @tag isc: 318
  test "ISC-318 a What's new line never says a bare approved" do
    line = fn s -> [%{"version" => "0.1.0", "date" => "2026-12-01", "summary" => s}] end
    assert {:error, msg} = WhatsNew.parse(line.("13 proposed definitions approved"))
    assert msg =~ "maintainer-approved"
    assert {:error, _} = WhatsNew.parse(line.("Approved by the group"))

    for ok <- ["13 definitions maintainer-approved", "2 WG0-approved", "FG-approved terms"],
        do: assert({:ok, _} = WhatsNew.parse(line.(ok)), ok)
  end

  @tag isc: 319
  test "ISC-319 the mix.exs version and every tag from v0.14.2 on have a What's new line" do
    listed = WhatsNew.entries() |> Enum.map(& &1.version) |> MapSet.new()
    current = Mix.Project.config()[:version]
    assert current in listed, "version #{current} in mix.exs has no line in data/whatsnew.yaml"

    {tags, _} = System.cmd("git", ["tag", "--list", "v*"], stderr_to_stdout: true)

    for "v" <> v <- String.split(tags, "\n", trim: true),
        match?({:ok, _}, Version.parse(v)),
        Version.compare(v, "0.14.2") != :lt,
        do: assert(v in listed, "tag v#{v} has no line in data/whatsnew.yaml")
  end

  @tag isc: 319
  test "ISC-319 WhatsNew.listed? says whether a version has a line" do
    assert WhatsNew.listed?("0.16.0")
    refute WhatsNew.listed?("99.0.0")
  end
end
