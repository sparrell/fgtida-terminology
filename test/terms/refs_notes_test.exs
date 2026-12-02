defmodule FgtidaTerminology.Terms.RefsNotesTest do
  use ExUnit.Case, async: true

  alias FgtidaTerminology.Terms.{Importer, Validator, YamlSafe}
  import FgtidaTerminology.TermsFixtures

  defp messages(dir), do: dir |> Validator.validate_dir() |> Enum.map(& &1.message)

  defp committed_entries,
    do:
      for(
        p <- Path.wildcard("data/fgtida/terms/*.yaml"),
        {:ok, t} = YamlSafe.load_file(p),
        e <- t["entries"],
        do: e
      )

  defp committed_bib, do: "data/fgtida/bibliography.yaml" |> YamlSafe.load_file() |> elem(1)

  @tag isc: 66
  test "ISC-66 an inline [b-...] key with no bibliography entry fails validation" do
    in_note =
      String.replace(term_text(), "NOTE 1 - a source note", "NOTE 1 - based on [b-NOPE]")

    assert Enum.any?(messages(group_dir(term: in_note)), &(&1 =~ "inline reference [b-NOPE]"))

    in_text =
      String.replace(term_text(), "A relationship between entities.", "See [b-ALSO-NOPE].")

    assert Enum.any?(messages(group_dir(term: in_text)), &(&1 =~ "[b-ALSO-NOPE]"))
    # a key the bibliography has is fine
    ok = String.replace(term_text(), "NOTE 1 - a source note", "NOTE 1 - see [b-ITU-T X.1252]")
    assert messages(group_dir(term: ok)) == []
  end

  @tag isc: 66
  test "ISC-66 every inline key in the committed data has a bibliography entry" do
    keys = MapSet.new(committed_bib(), & &1["key"])

    for e <- committed_entries(),
        k <-
          Importer.inline_refs([
            e["text"] | (e["source_notes"] || []) ++ (e["editor_notes"] || [])
          ]),
        do: assert(k in keys, "#{e["id"]} cites [#{k}]")
  end

  @tag isc: 67
  test "ISC-67 keys cited but listed nowhere are marked missing, with no invented citation" do
    missing = for b <- committed_bib(), b["missing"] == true, into: %{}, do: {b["key"], b}

    assert Map.keys(missing) |> Enum.sort() ==
             ["b-ITU-T X.arch-design", "b-ITU-T Y.2702", "b-NIST", "b-OIX-TFIS"]

    for {_k, b} <- missing do
      assert b["citation"] =~ ~r/^Cited in FG-TIDA-WG0-0\d\d but not listed in its bibliography$/
      assert b["url"] == nil and b["publisher"] == nil
    end
  end

  @tag isc: 68
  test "ISC-68 editor's notes are recognised in every spelling the contributions use" do
    for n <- [
          "Editor's note: x",
          "Editor’s note: x",
          "[Editor’s Note] x",
          "[Editor's Note] x",
          "  [editor's note] x"
        ],
        do: assert(Importer.editor_note?(n), n)

    for n <- [
          "NOTE – Based on [b-OIX-TFIS].",
          "[SOURCE:ISO/IEC 25010:2011, 4.1.3.2]",
          "Note: the editor's view"
        ],
        do: refute(Importer.editor_note?(n), n)
  end

  @tag isc: 68
  test "ISC-68 no committed source note is an editor's note" do
    for e <- committed_entries(),
        n <- e["source_notes"] || [],
        do: refute(Importer.editor_note?(n), "#{e["id"]}: #{String.slice(n, 0, 60)}")
  end
end
