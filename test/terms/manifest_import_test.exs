defmodule FgtidaTerminology.Terms.ManifestImportTest do
  @moduledoc """
  Contributions by others, imported through reviewed manifests under
  `import/fgtida/manifests/` (ISC-86..89). Tests tagged :manifest_source read the
  contributions themselves; point TERMS_MANIFEST_SOURCE at the WG0 datatracker copy.
  """
  use ExUnit.Case, async: true

  alias FgtidaTerminology.Terms.{Importer, YamlSafe}
  import FgtidaTerminology.TermsFixtures

  @expected %{
    "FG-TIDA-WG0-002" => 43,
    "FG-TIDA-WG0-044" => 10,
    "FG-TIDA-WG0-050" => 20,
    "FG-TIDA-WG0-058" => 9,
    "FG-TIDA-WG0-060" => 22,
    "FG-TIDA-WG0-080" => 81
  }

  defp manifests,
    do:
      for(
        p <- Importer.manifest_files("import/fgtida"),
        {:ok, m} = Importer.load_manifest(p),
        do: m
      )

  defp entries,
    do:
      for(
        p <- Path.wildcard("data/fgtida/terms/*.yaml"),
        {:ok, t} = YamlSafe.load_file(p),
        e <- t["entries"],
        do: e
      )

  defp docs_of(e), do: e["attributions"] |> Enum.map(& &1["contribution"]) |> Enum.uniq()

  @tag isc: 86
  test "ISC-86 each manifest's entries are all in the committed data, counted per contribution" do
    assert Map.new(manifests(), &{&1["contribution"], length(&1["entries"])}) == @expected

    for {doc, n} <- @expected do
      assert Enum.count(entries(), &(doc in docs_of(&1))) == n, doc
    end
  end

  @tag isc: 87
  test "ISC-87 every manifest entry carries its own authors' attribution, never the importer's" do
    by_doc = Map.new(manifests(), &{&1["contribution"], &1})

    for e <- entries(), doc <- docs_of(e), m = by_doc[doc] do
      mine = Enum.filter(e["attributions"], &(&1["contribution"] == doc))
      want = Enum.map(m["attributions"], &{&1["contributor"], &1["organization"]})
      assert Enum.map(mine, &{&1["contributor"], &1["organization"]}) == want, e["id"]
      assert Enum.all?(mine, &(&1["date"] == to_string(m["date"])))
      refute Enum.any?(mine, &(&1["contributor"] == "Duncan Sparrell"))
      assert e["status"] == "contributed"
      assert Enum.any?(e["status_history"], &(&1["by"] == doc))
    end
  end

  @tag isc: 88
  test "ISC-88 a malformed manifest is reported and nothing is written" do
    {dir, imp} = contributions_dir()
    File.mkdir_p!(Path.join(imp, "manifests"))

    File.write!(Path.join(imp, "manifests/FG-TIDA-WG0-999.yaml"), """
    contribution: FG-TIDA-WG0-999
    date: "2026-11-30"
    source_file: x.rst
    attributions:
    - contributor: Someone
    entries:
    - term: x
      kind: opinion
      origin: new
      text: y
    """)

    plan = Importer.plan(dir, import_dir: imp)
    msgs = Enum.map(plan.report.unparsed, & &1.text)
    assert Enum.any?(msgs, &(&1 =~ "attributions need contributor and organization"))
    assert Enum.any?(msgs, &(&1 =~ "entry 1: kind must be one of"))
    refute Map.has_key?(plan.report.counts, "FG-TIDA-WG0-999")
  end

  @tag isc: 88
  test "ISC-88 a valid manifest adds entries with its own attribution and a stable id" do
    {dir, imp} = contributions_dir()
    File.mkdir_p!(Path.join(imp, "manifests"))

    File.write!(Path.join(imp, "manifests/FG-TIDA-WG0-998.yaml"), """
    contribution: FG-TIDA-WG0-998
    date: 2026-11-30
    source_file: x.rst
    attributions:
    - contributor: A Person
      organization: An Org
    entries:
    - term: trust
      kind: definition
      origin: new
      clause: "2.1"
      text: "a  belief\\n in   something"
    """)

    plan = Importer.plan(dir, import_dir: imp)
    assert plan.report.counts["FG-TIDA-WG0-998"] == 1
    e = Enum.find(plan.terms["trust"].entries, &(&1.doc == "FG-TIDA-WG0-998"))
    assert e.id == "trust-new-wg0-998"
    assert e.text == "a belief in something"

    assert e.attributions == [
             [
               {"contributor", "A Person"},
               {"organization", "An Org"},
               {"date", "2026-11-30"},
               {"contribution", "FG-TIDA-WG0-998"}
             ]
           ]
  end

  # ---------- against the contributions themselves

  defp norm(s), do: Importer.normalize(s)

  # Grid-table cells become their own segments, so a multi-line cell reads as one run of text.
  defp flatten(text) do
    lines = String.split(text, "\n")
    border = ~r/^\+[-=+]+\+\s*$/

    {out, _} =
      Enum.reduce(lines, {[], nil}, fn l, {out, tbl} ->
        cond do
          Regex.match?(border, l) ->
            bounds = for [{i, _}] <- Regex.scan(~r/\+/, l, return: :index), do: i
            {out ++ cells(tbl), {bounds, Enum.map(tl(bounds), fn _ -> [] end)}}

          tbl != nil and String.starts_with?(l, "|") ->
            {bounds, cols} = tbl

            cols =
              Enum.with_index(cols, fn col, j ->
                from = Enum.at(bounds, j) + 1
                col ++ [String.slice(l, from, Enum.at(bounds, j + 1) - from) |> String.trim()]
              end)

            {out, {bounds, cols}}

          true ->
            {out ++ cells(tbl) ++ [l], nil}
        end
      end)

    norm(Enum.join(out, "\n"))
  end

  defp cells(nil), do: []
  defp cells({_, cols}), do: Enum.map(cols, &("\u0000" <> Enum.join(&1, " ") <> "\u0000"))

  @tag :manifest_source
  @tag isc: 89
  test "ISC-89 every manifest text and note appears verbatim in its contribution" do
    src = Application.fetch_env!(:fgtida_terminology, :manifest_source)

    misses =
      for m <- manifests(),
          body = flatten(File.read!(Path.join(src, m["source_file"]))),
          e <- m["entries"],
          piece <- [e["text"] | List.wrap(e["source_notes"]) ++ List.wrap(e["editor_notes"])],
          is_binary(piece) and piece != "",
          not String.contains?(body, norm(piece)),
          do: {m["contribution"], e["term"], String.slice(piece, 0, 80)}

    assert misses == []
  end
end
