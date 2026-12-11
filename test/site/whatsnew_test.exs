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

    assert hd(WhatsNew.entries()).version == "0.16.0"
  end

  @tag isc: 301
  test "ISC-301 the translation release links issue 9 and its how-to" do
    e = Enum.find(WhatsNew.entries(), &(&1.version == "0.15.0"))
    assert e.issue == 9 and e.howto == "translations"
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
    assert versions == Enum.sort(versions, {:desc, Version}) and versions == Enum.uniq(versions)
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
  test "ISC-304 the translations how-to explains the pointers", %{conn: conn} do
    t = doc(conn, ~p"/howto/translations") |> text("main")
    for f <- ~w(lang label link source), do: assert(t =~ f)
    assert t =~ "ITU" and t =~ "contribution"
    assert t =~ "other languages can be added"
    refute t =~ "never comes from AI"
    assert t =~ "pull request"
    assert t =~ "Technical Report" and t =~ "Technical Specification"
    assert "translations" in Enum.map(HowtoHTML.pages(), & &1.slug)
  end
end
