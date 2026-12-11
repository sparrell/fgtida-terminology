defmodule FgtidaTerminology.Terms.MultilingualTest do
  # F22: an entry may point at versions of its source in other languages (ITU or a contribution).
  # The pointers live on the site only; the Technical Report and Specification stay English.
  use ExUnit.Case, async: true

  alias FgtidaTerminology.{Report, Spec}
  alias FgtidaTerminology.Terms.{TermYaml, Validator, YamlSafe}
  import FgtidaTerminology.TermsFixtures

  @good """
    multilingual:
    - lang: fr
      label: confiance
      link: "https://www.itu.int/rec/T-REC-X.1252-202104-I/fr"
      source: b-ITU-T X.1252
    - lang: es
      link: "https://tida-datatracker.org/doc/fg-tida-contribution-999/"
      source: FG-TIDA-WG0-999
  """

  defp with_multilingual(block) do
    text = term_text()
    assert String.ends_with?(text, "    by: FG-TIDA-WG0-047\n")
    text <> block
  end

  defp messages(term),
    do: group_dir(term: term) |> Validator.validate_dir() |> Enum.map(& &1.message)

  defp item(fields) do
    "  multilingual:\n" <>
      (fields
       |> Enum.with_index()
       |> Enum.map_join(fn {{k, v}, i} ->
         "#{if i == 0, do: "  - ", else: "    "}#{k}: #{v}\n"
       end))
  end

  @base [
    lang: "fr",
    label: "confiance",
    link: "https://www.itu.int/rec/x/fr",
    source: "b-ITU-T X.1252"
  ]

  @tag isc: 297
  test "ISC-297 an entry with multilingual (lang, optional label, link, source) is valid" do
    assert messages(with_multilingual(@good)) == []
  end

  @tag isc: 297
  test "ISC-297 an entry without multilingual is still valid" do
    assert messages(term_text()) == []
  end

  @tag isc: 298
  test "ISC-298 the validator refuses a bad multilingual item" do
    bad = [
      {Keyword.put(@base, :lang, "en"), "lang"},
      {Keyword.put(@base, :lang, "de"), "lang"},
      {Keyword.delete(@base, :lang), "lang"},
      {Keyword.delete(@base, :link), "link"},
      {Keyword.put(@base, :link, "http://www.itu.int/rec/x/fr"), "link"},
      {Keyword.put(@base, :link, "javascript:alert(1)"), "link"},
      {Keyword.delete(@base, :source), "source"},
      {Keyword.put(@base, :source, "b-NOPE"), "source"},
      {Keyword.put(@base, :label, "\"line one\\nline two\""), "label"},
      {Keyword.put(@base, :label, String.duplicate("x", 201)), "label"},
      {Keyword.put(@base, :text, "a translated definition"), "unknown field"}
    ]

    for {fields, word} <- bad do
      msgs = messages(with_multilingual(item(fields)))

      assert Enum.any?(msgs, &(&1 =~ "multilingual" and &1 =~ word)),
             "#{inspect(fields)} should fail on #{word}, got #{inspect(msgs)}"
    end
  end

  @tag isc: 298
  test "ISC-298 the same language twice on one entry fails, and multilingual must be a list" do
    twice =
      @good <>
        "  - lang: fr\n    link: https://www.itu.int/other/fr\n    source: b-ITU-T X.1252\n"

    assert Enum.any?(messages(with_multilingual(twice)), &(&1 =~ "fr" and &1 =~ "more than once"))

    assert Enum.any?(
             messages(with_multilingual("  multilingual: fr\n")),
             &(&1 =~ "multilingual must be a list")
           )
  end

  @tag isc: 299
  test "ISC-299 a term file with multilingual round-trips byte for byte, multilingual last" do
    # Start from the fixture as the writer formats it, then add the multilingual block.
    {:ok, plain} = YamlSafe.load_file(Path.join(group_dir(), "terms/trust.yaml"))
    text = TermYaml.encode(plain) <> @good
    path = Path.join(group_dir(term: text), "terms/trust.yaml")
    {:ok, t} = YamlSafe.load_file(path)
    assert TermYaml.encode(t) == text
  end

  @tag isc: 300
  test "ISC-300 the TR and TS output is the same with or without multilingual" do
    {plain, translated} =
      for term <- [term_text(), with_multilingual(@good)] do
        dir = group_dir(term: String.replace(term, "status: contributed", "status: fg"))
        {:ok, r} = Report.build(dir, statuses: ["fg"])
        assert r.count == 1
        r
      end
      |> List.to_tuple()

    assert translated.definitions == plain.definitions
    assert translated.references == plain.references
    refute translated.definitions =~ "confiance"
    refute translated.references =~ "fg-tida-contribution-999"
  end

  @tag isc: 300
  test "ISC-300 the Technical Specification chapters ignore multilingual" do
    root = tmp_dir("spec-tr")
    dir = Path.join(root, "fgtida")
    File.cp_r!("data/fgtida", dir)
    path = Path.join(dir, "terms/trust.yaml")
    {:ok, t} = YamlSafe.load_file(path)
    {:ok, before} = Spec.build(dir)

    [e | rest] = t["entries"]

    e =
      Map.put(e, "multilingual", [
        %{
          "lang" => "fr",
          "label" => "confiance",
          "link" => "https://www.itu.int/x/fr",
          "source" => e["origin"]
        }
      ])

    File.write!(path, TermYaml.encode(%{t | "entries" => [e | rest]}))
    assert Validator.validate_dir(dir) == []
    {:ok, after_} = Spec.build(dir)
    assert after_.files == before.files
  end

  @tag isc: 306
  test "ISC-306 the old field name translations is refused with its new name" do
    old = String.replace(@good, "multilingual:", "translations:")
    assert Enum.any?(messages(with_multilingual(old)), &(&1 =~ "now called multilingual"))
  end

  @tag isc: 307
  test "ISC-307 the entry card shows each other-language version with its link and source" do
    import Phoenix.LiveViewTest
    dir = group_dir(term: with_multilingual(@good))
    c = FgtidaTerminology.Catalog.get(dir)
    [e] = c.by_slug["trust"].entries

    html =
      render_component(&FgtidaTerminologyWeb.TermComponents.entry_card/1,
        entry: e,
        catalog: c,
        self: "trust"
      )

    d = LazyHTML.from_fragment(html)
    rows = LazyHTML.query(d, ".multilingual li")
    assert Enum.count(rows) == 2
    t = rows |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
    assert t =~ "French" and t =~ "confiance" and t =~ "b-ITU-T X.1252"
    assert t =~ "Spanish" and t =~ "FG-TIDA-WG0-999"
    hrefs = LazyHTML.query(d, ".multilingual a") |> LazyHTML.attribute("href")
    assert "https://www.itu.int/rec/T-REC-X.1252-202104-I/fr" in hrefs
    assert "https://tida-datatracker.org/doc/fg-tida-contribution-999/" in hrefs

    plain = FgtidaTerminology.Catalog.get(group_dir()).by_slug["trust"].entries |> hd()

    none =
      render_component(&FgtidaTerminologyWeb.TermComponents.entry_card/1,
        entry: plain,
        catalog: c,
        self: "trust"
      )

    refute none =~ "multilingual"
  end

  @tag isc: 315
  test "ISC-315 an optional contributor is accepted, written last, and a bad one refused" do
    good = @good <> "    contributor: Siefollah (sFractal test)\n"
    assert messages(with_multilingual(good)) == []

    {:ok, plain} = YamlSafe.load_file(Path.join(group_dir(), "terms/trust.yaml"))
    text = TermYaml.encode(plain) <> good
    {:ok, t} = YamlSafe.load_file(Path.join(group_dir(term: text), "terms/trust.yaml"))
    assert TermYaml.encode(t) == text

    for bad <- ["\"\"", "\"a\\nb\"", String.duplicate("x", 201)] do
      m = messages(with_multilingual(@good <> "    contributor: #{bad}\n"))
      assert Enum.any?(m, &(&1 =~ "contributor")), inspect({bad, m})
    end
  end

  @tag isc: 316
  test "ISC-316 the entry card shows the contributor when there is one" do
    import Phoenix.LiveViewTest
    good = @good <> "    contributor: Ren Min\n"
    dir = group_dir(term: with_multilingual(good))
    c = FgtidaTerminology.Catalog.get(dir)
    [e] = c.by_slug["trust"].entries

    html =
      render_component(&FgtidaTerminologyWeb.TermComponents.entry_card/1,
        entry: e,
        catalog: c,
        self: "trust"
      )

    rows =
      LazyHTML.from_fragment(html)
      |> LazyHTML.query(".multilingual li")
      |> Enum.map(&LazyHTML.text/1)

    assert Enum.count(rows, &(&1 =~ "Ren Min")) == 1
  end
end
