defmodule FgtidaTerminology.Terms.ValidatorTest do
  use ExUnit.Case, async: true

  alias FgtidaTerminology.Terms.{Validator, YamlSafe}
  import FgtidaTerminology.TermsFixtures

  defp messages(dir), do: dir |> Validator.validate_dir() |> Enum.map(& &1.message)

  defp swap(text, from, to) do
    assert String.contains?(text, from), "fixture holds #{inspect(from)}"
    String.replace(text, from, to, global: false)
  end

  test "the fixture group is valid" do
    assert messages(group_dir()) == []
  end

  @tag isc: 21
  test "ISC-21 a definition id used twice fails" do
    dir =
      group_dir(
        extra: [{"trust-copy.yaml", term_text() |> swap("slug: trust", "slug: trust-copy")}]
      )

    assert Enum.any?(messages(dir), &(&1 =~ "used 2 times"))
  end

  @tag isc: 22
  test "ISC-22 an origin key not in the bibliography fails" do
    dir = group_dir(term: swap(term_text(), "origin: b-ITU-T X.1252", "origin: b-NOPE"))
    assert Enum.any?(messages(dir), &(&1 =~ "neither new nor a bibliography key"))
  end

  @tag isc: 22
  test "ISC-22 origin new is accepted" do
    dir = group_dir(term: swap(term_text(), "origin: b-ITU-T X.1252", "origin: new"))
    assert messages(dir) == []
  end

  @tag isc: 23
  test "ISC-23 a see override with a missing target fails, an existing one passes" do
    good =
      swap(
        term_text(),
        "  status: contributed\n",
        "  see:\n    trust: trust\n  status: contributed\n"
      )

    assert messages(group_dir(term: good)) == []

    bad =
      swap(
        term_text(),
        "  status: contributed\n",
        "  see:\n    trust: no-such-term\n  status: contributed\n"
      )

    assert Enum.any?(messages(group_dir(term: bad)), &(&1 =~ "see target"))
  end

  @tag isc: 24
  test "ISC-24 a status off the ladder fails" do
    dir = group_dir(term: swap(term_text(), "  status: contributed\n", "  status: approved\n"))
    assert Enum.any?(messages(dir), &(&1 =~ "not on the group's ladder"))
  end

  @tag isc: 25
  test "ISC-25 a contributed definition with no attribution fails" do
    text = term_text()
    [before, rest] = String.split(text, "  attributions:\n", parts: 2)
    [_attrs, after_] = String.split(rest, "  status_history:\n", parts: 2)
    dir = group_dir(term: before <> "  status_history:\n" <> after_)
    assert Enum.any?(messages(dir), &(&1 =~ "needs at least one attribution"))
  end

  @tag isc: 25
  test "ISC-25 an attribution missing its contribution number fails" do
    dir = group_dir(term: swap(term_text(), "    contribution: FG-TIDA-WG0-047\n", ""))
    assert Enum.any?(messages(dir), &(&1 =~ "missing contribution"))
  end

  @tag isc: 91
  test "ISC-91 a provision may omit its text only when it carries a citation" do
    prov = swap(term_text(), "  kind: definition\n", "  kind: provision\n")
    no_text = swap(prov, "  text: A relationship between entities.\n", "  text: \"\"\n")

    with_cit =
      swap(no_text, "  clause: \"6.81\"\n", "  clause: \"6.81\"\n  citation: \"X.1252, 6.81\"\n")

    assert messages(group_dir(term: with_cit)) == []
    assert Enum.any?(messages(group_dir(term: no_text)), &(&1 =~ "text is required"))

    defn = swap(with_cit, "  kind: provision\n", "  kind: definition\n")
    assert Enum.any?(messages(group_dir(term: defn)), &(&1 =~ "text is required"))
  end

  @tag isc: 19
  test "ISC-19 a status history entry missing its document fails" do
    dir = group_dir(term: swap(term_text(), "    by: FG-TIDA-WG0-047\n", ""))
    assert Enum.any?(messages(dir), &(&1 =~ "status_history entry is missing by"))
  end

  @tag isc: 11
  test "ISC-11 a named TR editor fails validation" do
    dir =
      group_dir(
        group:
          "name: T\nladder: [contributed]\nkey_prefix: b-\noutput_path: o\ntr_editor: Someone\n"
      )

    assert Enum.any?(messages(dir), &(&1 =~ "tr_editor"))
  end

  @tag isc: 57
  test "ISC-57 an unknown kind fails" do
    dir = group_dir(term: swap(term_text(), "kind: definition", "kind: opinion"))
    assert Enum.any?(messages(dir), &(&1 =~ "kind must be one of"))
  end

  @tag isc: 28
  test "ISC-28 the committed data validates" do
    {out, code} = System.cmd("mix", ["terms.validate"], stderr_to_stdout: true)
    assert code == 0, out
  end

  # ---------- the committed data's shape

  defp committed,
    do: Path.wildcard("data/*/terms/*.yaml") |> Enum.map(&elem(YamlSafe.load_file(&1), 1))

  defp entries, do: for(t <- committed(), e <- t["entries"], do: e)

  @tag isc: 11
  test "ISC-11 tr_editor is empty in every committed group config" do
    for path <- Path.wildcard("data/*/group.yaml") do
      {:ok, g} = YamlSafe.load_file(path)
      assert Map.has_key?(g, "tr_editor"), "#{path} has the field"
      assert g["tr_editor"] in [nil, ""], "#{path} names no editor"
    end
  end

  @tag isc: 12
  test "ISC-12 each group config names its settings" do
    paths = Path.wildcard("data/*/group.yaml")
    assert paths != []

    for path <- paths do
      {:ok, g} = YamlSafe.load_file(path)
      assert is_list(g["ladder"]) and g["ladder"] != []
      assert is_binary(g["key_prefix"])
      assert is_binary(g["output_path"])
    end
  end

  @tag isc: 48
  test "ISC-48 the fgtida ladder" do
    {:ok, g} = YamlSafe.load_file("data/fgtida/group.yaml")
    assert g["ladder"] == ["contributed", "maintainer-approved", "wg0", "fg"]
    assert g["off_ladder"] == ["rejected", "withdrawn", "superseded"]
  end

  @tag isc: 13
  test "ISC-13 every term file holds one term with a list of entries" do
    for {path, t} <- Enum.zip(Path.wildcard("data/*/terms/*.yaml"), committed()) do
      assert is_binary(t["term"]) and t["slug"] == Path.basename(path, ".yaml")
      assert is_list(t["entries"]) and t["entries"] != []
      assert t["abbreviation"] == nil or is_binary(t["abbreviation"])
    end
  end

  @tag isc: 14
  test "ISC-14 definition ids are unique across the group" do
    ids = Enum.map(entries(), & &1["id"])
    assert length(ids) == length(Enum.uniq(ids))
  end

  @tag isc: 15
  test "ISC-15 source notes and editor's notes are separate fields" do
    for e <- entries() do
      # one rule for "is this the editor's note", shared with the importer (any apostrophe, bracketed or not)
      assert Enum.all?(
               e["source_notes"] || [],
               &(not FgtidaTerminology.Terms.Importer.editor_note?(&1))
             )

      # RST imports classify by the note marker; a manifest classifies by the source's own
      # "Editor's notes" heading, so its notes carry no marker (manifest_import_test.exs).
      # A note typed on the proposal form is the proposer's own words, with no marker either.
      if Enum.any?(
           e["attributions"],
           &(&1["organization"] == "sFractal Consulting" and
               &1["contribution"] =~ ~r/^FG-[A-Z]+-WG0-\d+$/)
         ),
         do:
           assert(
             Enum.all?(e["editor_notes"] || [], &FgtidaTerminology.Terms.Importer.editor_note?/1)
           )
    end
  end

  @tag isc: 16
  test "ISC-16 origin is new or a bibliography key" do
    for e <- entries(), do: assert(e["origin"] == "new" or String.starts_with?(e["origin"], "b-"))
  end

  @tag isc: 17
  test "ISC-17 every status is on the ladder" do
    {:ok, g} = YamlSafe.load_file("data/fgtida/group.yaml")
    for e <- entries(), do: assert(e["status"] in (g["ladder"] ++ g["off_ladder"]))
  end

  @tag isc: 18
  test "ISC-18 contributed entries carry complete attributions" do
    for e <- entries(), e["status"] == "contributed" do
      assert [_ | _] = e["attributions"]

      for a <- e["attributions"],
          do:
            assert(
              Enum.all?(
                ~w(contributor organization date contribution),
                &(is_binary(a[&1]) and a[&1] != "")
              )
            )
    end
  end

  @tag isc: 19
  test "ISC-19 every status history entry names date and document" do
    for e <- entries(), h <- e["status_history"] do
      assert Enum.all?(~w(status date by), &(is_binary(h[&1]) and h[&1] != ""))
    end
  end

  @tag isc: 20
  test "ISC-20 bibliography entries carry their fields" do
    {:ok, bib} = YamlSafe.load_file("data/fgtida/bibliography.yaml")

    for b <- bib do
      assert String.starts_with?(b["key"], "b-")
      assert is_binary(b["citation"]) and b["citation"] != ""
      assert b["draft"] in [nil, true, false]
      assert b["url"] == nil or String.starts_with?(b["url"], "http")
      assert b["publisher"] == nil or is_binary(b["publisher"])
    end
  end

  @tag isc: 57
  test "ISC-57 every committed entry has a known kind" do
    for e <- entries(), do: assert(e["kind"] in ~w(definition provision undefined))
  end
end
