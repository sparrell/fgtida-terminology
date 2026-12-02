defmodule FgtidaTerminology.Terms.ImporterTest do
  use ExUnit.Case, async: true

  alias FgtidaTerminology.Terms.{Importer, YamlSafe}
  import FgtidaTerminology.TermsFixtures

  # ---------- fixture contributions (no outside files needed)

  @tag isc: 29
  test "ISC-29 the importer reads the directory given on the command line" do
    {dir, imp} = contributions_dir()
    plan = Importer.plan(dir, import_dir: imp)
    assert plan.report.counts == %{"FG-TIDA-WG0-901" => 2, "FG-TIDA-WG0-902" => 2}

    {out, code} = System.cmd("mix", ["terms.import"], stderr_to_stdout: true)
    assert code != 0
    assert out =~ "--from"
  end

  @tag isc: 36
  test "ISC-36 a term in several contributions becomes one term" do
    {dir, imp} = contributions_dir()
    plan = Importer.plan(dir, import_dir: imp)
    assert Map.keys(plan.terms) |> Enum.sort() == ["trust", "trust-anchor", "trusty"]
  end

  @tag isc: 52
  test "ISC-52 an identical definition in two contributions is stored once with both attributions" do
    {dir, imp} = contributions_dir()
    [entry] = Importer.plan(dir, import_dir: imp).terms["trust"].entries
    docs = for a <- entry.attributions, {"contribution", d} <- a, do: d
    assert docs == ["FG-TIDA-WG0-901", "FG-TIDA-WG0-902"]
    assert length(entry.history) == 2
  end

  @tag isc: 37
  test "ISC-37 an unparsed line is listed and the import fails without writing" do
    {dir, imp} = contributions_dir(extra_line: "\nA stray paragraph that is not an entry.")
    plan = Importer.plan(dir, import_dir: imp)
    assert [%{text: "A stray paragraph that is not an entry."}] = plan.report.unparsed

    data = tmp_dir("data")
    args = ["terms.import", "--from", dir, "--import", imp, "--data", data, "--group", "g"]
    {out, code} = System.cmd("mix", args, stderr_to_stdout: true)
    assert code != 0
    assert out =~ "unparsed FG-TIDA-WG0-901 line"
    assert Path.wildcard(Path.join(data, "g/terms/*.yaml")) == []

    {_out, code} = System.cmd("mix", args ++ ["--allow-unparsed"], stderr_to_stdout: true)
    assert code == 0
  end

  # ---------- the real contributions (tag :source; needs TERMS_SOURCE)

  defp source, do: Application.fetch_env!(:fgtida_terminology, :terms_source)
  defp contributions, do: Importer.submitted(source())

  defp rst(c, file), do: File.read!(Path.join([source(), c.dir, "src/doc/chapters", file]))
  defp norm(s), do: Importer.normalize(s)

  defp committed_terms,
    do: Path.wildcard("data/fgtida/terms/*.yaml") |> Enum.map(&elem(YamlSafe.load_file(&1), 1))

  # The RST-imported entries (Duncan's four contributions); manifest entries are
  # checked in manifest_import_test.exs.
  @rst_docs ~w(FG-TIDA-WG0-045 FG-TIDA-WG0-046 FG-TIDA-WG0-047 FG-TIDA-WG0-048)
  defp entries,
    do:
      for(
        t <- committed_terms(),
        e <- t["entries"],
        Enum.any?(docs_of(e), &(&1 in @rst_docs)),
        do: e
      )

  defp docs_of(e), do: Enum.map(e["attributions"], & &1["contribution"]) |> Enum.uniq()
  defp entries_of(doc), do: Enum.filter(entries(), &(doc in docs_of(&1)))

  defp bib,
    do:
      "data/fgtida/bibliography.yaml"
      |> YamlSafe.load_file()
      |> elem(1)
      |> Map.new(&{&1["key"], &1})

  defp rst_entry_count(c),
    do: Regex.scan(~r/^\*\*[^*]+\*\* \[/m, rst(c, "02_definitions.rst")) |> length()

  @expected %{
    "FG-TIDA-WG0-045" => 13,
    "FG-TIDA-WG0-046" => 6,
    "FG-TIDA-WG0-047" => 89,
    "FG-TIDA-WG0-048" => 22
  }

  @tag :source
  @tag isc: 30
  test "ISC-30 imported counts equal the RST entry counts" do
    assert Enum.map(contributions(), & &1.doc) |> Enum.sort() ==
             Map.keys(@expected) |> Enum.sort()

    for c <- contributions() do
      assert rst_entry_count(c) == @expected[c.doc], "#{c.doc} RST count"
      assert length(entries_of(c.doc)) == @expected[c.doc], "#{c.doc} imported count"
    end
  end

  @tag :source
  @tag isc: 31
  test "ISC-31 every imported text and note appears verbatim in its RST" do
    by_doc = Map.new(contributions(), &{&1.doc, norm(rst(&1, "02_definitions.rst"))})

    mismatches =
      for e <- entries(),
          doc <- docs_of(e),
          piece <- [e["text"] | (e["source_notes"] || []) ++ (e["editor_notes"] || [])],
          piece != "",
          not String.contains?(by_doc[doc], piece),
          do: {e["id"], piece}

    assert mismatches == []
  end

  @tag :source
  @tag isc: 32
  test "ISC-32 every imported entry has status contributed" do
    assert length(entries()) == 130
    assert Enum.all?(entries(), &(&1["status"] == "contributed"))
  end

  @tag :source
  @tag isc: 49
  test "ISC-49 every imported entry carries the submitter's attribution" do
    dates = Map.new(contributions(), &{&1.doc, &1.date})

    for e <- entries(), a <- e["attributions"] do
      assert a["contributor"] == "Duncan Sparrell"
      assert a["organization"] == "sFractal Consulting"
      assert a["date"] == dates[a["contribution"]]
    end
  end

  @tag :source
  @tag isc: 38
  test "ISC-38 no attribution is dropped: 130 (entry, contribution) pairs" do
    assert entries() |> Enum.map(&length(&1["attributions"])) |> Enum.sum() == 130
  end

  @tag :source
  @tag isc: 33
  test "ISC-33 every [b-...] key in WG0-045/046 resolves with its citation text" do
    b = bib()

    for c <- contributions(), c.doc in ["FG-TIDA-WG0-045", "FG-TIDA-WG0-046"] do
      cited =
        Regex.scan(~r/\[(b-[^\],]+)/, rst(c, "02_definitions.rst"))
        |> Enum.map(&Enum.at(&1, 1))
        |> Enum.uniq()

      assert cited != []

      for key <- cited do
        assert Map.has_key?(b, key), "#{key} from #{c.doc}"

        assert String.contains?(norm(rst(c, "07_references.rst")), b[key]["citation"]),
               "#{key} citation text"
      end
    end
  end

  @tag :source
  @tag isc: 34
  test "ISC-34 every inline citation in WG0-047/048 resolves to a bibliography key" do
    b = bib()
    inline = Enum.filter(entries(), &(hd(docs_of(&1)) in ["FG-TIDA-WG0-047", "FG-TIDA-WG0-048"]))
    assert length(inline) == 111
    for e <- inline, do: assert(Map.has_key?(b, e["origin"]), "#{e["id"]} origin #{e["origin"]}")
  end

  @tag :source
  @tag isc: 50
  test "ISC-50 every WG0-047/048 entry keeps its full inline citation" do
    by_doc = Map.new(contributions(), &{&1.doc, rst(&1, "02_definitions.rst")})

    for e <- entries(), doc = hd(docs_of(e)), doc in ["FG-TIDA-WG0-047", "FG-TIDA-WG0-048"] do
      assert is_binary(e["citation"]), e["id"]
      assert String.contains?(by_doc[doc], "[" <> e["citation"] <> "]:"), e["id"]
    end
  end

  @tag :source
  @tag isc: 35
  test "ISC-35 every [DRAFT] entry keeps its mark" do
    rst_drafts =
      contributions()
      |> Enum.map(&length(Regex.scan(~r/\]: \[DRAFT\]/, rst(&1, "02_definitions.rst"))))
      |> Enum.sum()

    assert rst_drafts > 0
    assert Enum.count(entries(), &String.starts_with?(&1["text"], "[DRAFT]")) == rst_drafts
  end

  @tag :source
  @tag isc: 51
  test "ISC-51 sources cited by [DRAFT] entries are flagged draft" do
    b = bib()

    for e <- entries(),
        String.starts_with?(e["text"], "[DRAFT]"),
        do: assert(b[e["origin"]]["draft"] == true, e["origin"])
  end

  @tag :source
  @tag isc: 58
  test "ISC-58 the 8 Related provisions entries import as provisions" do
    [c] = Enum.filter(contributions(), &(&1.doc == "FG-TIDA-WG0-048"))
    [_, tail] = String.split(rst(c, "02_definitions.rst"), "Related provisions\n", parts: 2)
    assert length(Regex.scan(~r/^\*\*/m, tail)) == 8

    provisions = Enum.filter(entries(), &(&1["kind"] == "provision"))
    assert length(provisions) == 8
    assert Enum.all?(provisions, &(docs_of(&1) == ["FG-TIDA-WG0-048"]))
  end

  @tag :source
  @tag isc: 59
  test "ISC-59 (no definition) entries import as undefined" do
    rst_count =
      contributions()
      |> Enum.map(&length(Regex.scan(~r/\]: \(no definition\)/, rst(&1, "02_definitions.rst"))))
      |> Enum.sum()

    undefined = Enum.filter(entries(), &(&1["kind"] == "undefined"))
    assert rst_count > 0
    assert length(undefined) == rst_count
    assert Enum.all?(undefined, &(&1["text"] == ""))
  end
end
