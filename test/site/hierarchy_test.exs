defmodule FgtidaTerminologyWeb.HierarchyTest do
  # Issues 12 and 11: sources sit in a hierarchy of bodies, filtered at any level, and a
  # source that is a legal text carries a tag with its jurisdiction.
  # Not async: points the app's data_dir at a fixture.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import FgtidaTerminology.TermsFixtures, only: [group_dir: 1]
  alias FgtidaTerminology.{Catalog, Report, Search}
  alias FgtidaTerminology.Terms.Validator

  @group """
  name: TEST
  title: Test group
  ladder: [contributed, wg0, fg]
  off_ladder: [rejected, withdrawn, superseded]
  hidden: [rejected, withdrawn, superseded]
  key_prefix: b-
  output_path: output/test
  tr_editor:
  """

  @bib """
  - key: b-ITU-T X.1252
    citation: Recommendation ITU-T X.1252 (04/2021)
    body: itu.t.sg17
  - key: b-FG One
    citation: A focus group document
    body: itu.t.fg-one
  - key: b-ITU-R One
    citation: An ITU-R document
    body: itu.r
  - key: b-IETF RFC 1
    citation: IETF RFC 1
    body: ietf
  - key: b-Law One
    citation: Regulation One
    body: xx
    legal: true
  - key: b-Law Two
    citation: A state statute
    body: xx.yy
    legal: true
  - key: b-Agency
    citation: An agency glossary
    body: xx.agency
  - key: b-NoBody
    citation: A source with no body
  """

  @bodies """
  bodies:
  - id: itu
    name: ITU
    a5: true
    licence: itu-terms
  - id: itu.t
    name: ITU-T
  - id: itu.t.sg17
    name: SG17
  - id: itu.t.fg-one
    name: FG-ONE
    a5: false
  - id: itu.r
    name: ITU-R
  - id: ietf
    name: IETF
    a5: true
  - id: xx
    name: Exampleland
    a5: false
    jurisdiction: Exampleland
  - id: xx.yy
    name: Whyland
    jurisdiction: Whyland, Exampleland
  - id: xx.agency
    name: Exampleland Standards Agency
  - id: unused
    name: Nobody Cites This
    a5: false
  - id: unused.child
    name: Cited By Nobody
  """

  @licences """
  - key: itu-terms
    name: ITU terms
  """

  defp entry(id, origin) do
    """
    - id: #{id}
      kind: definition
      text: "Text of #{id}."
      origin: #{origin}
      status: contributed
      attributions:
      - contributor: Duncan Sparrell
        organization: sFractal Consulting
        date: "2026-11-23"
        contribution: FG-TIDA-WG0-047
      status_history:
      - status: contributed
        date: "2026-11-23"
        by: FG-TIDA-WG0-047
    """
  end

  # `unused` and `unused.child` are dropped by default: the validator refuses a body no
  # source sits at or below, and most tests want a clean fixture.
  defp fixture(opts \\ []) do
    trust =
      "term: trust\nslug: trust\nentries:\n" <>
        entry("trust-sg17", "b-ITU-T X.1252") <>
        entry("trust-fg", "b-FG One") <>
        entry("trust-itur", "b-ITU-R One") <>
        entry("trust-ietf", "b-IETF RFC 1") <>
        entry("trust-law", "b-Law One") <>
        entry("trust-law2", "b-Law Two") <>
        entry("trust-agency", "b-Agency") <>
        entry("trust-nobody", "b-NoBody") <>
        entry("trust-new", "new")

    dir = group_dir(group: @group, bib: Keyword.get(opts, :bib, @bib), term: trust)

    bodies =
      Keyword.get_lazy(opts, :bodies, fn ->
        String.replace(@bodies, ~r/- id: unused\n.*\z/s, "")
      end)

    File.write!(Path.join(dir, "bodies.yaml"), bodies)
    File.write!(Path.join(dir, "licences.yaml"), @licences)
    dir
  end

  defp use_dir(dir) do
    old = Application.get_env(:fgtida_terminology, :data_dir)
    Application.put_env(:fgtida_terminology, :data_dir, dir)

    on_exit(fn ->
      if old,
        do: Application.put_env(:fgtida_terminology, :data_dir, old),
        else: Application.delete_env(:fgtida_terminology, :data_dir)
    end)
  end

  defp doc(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()
  defp text(d, sel), do: d |> LazyHTML.query(sel) |> LazyHTML.text() |> squash()
  defp squash(s), do: s |> String.replace(~r/\s+/u, " ") |> String.trim()
  defp count(d, sel), do: Enum.count(LazyHTML.query(d, sel))
  defp messages(dir), do: Enum.map(Validator.validate_dir(dir), & &1.message)
  defp ids(results), do: for(r <- results, e <- r.entries, do: e.id) |> Enum.sort()

  defp entry_of(c, id), do: c.by_entry_id[id] |> elem(1)

  # ---------- issue 12: the hierarchy

  @tag isc: 274
  test "ISC-274 a source names its body by id and the catalog gives the names from the top down" do
    dir = fixture()
    assert Validator.validate_dir(dir) == []
    c = Catalog.build(dir)

    assert Catalog.body_of(c, entry_of(c, "trust-sg17")) == "itu.t.sg17"
    assert Catalog.body_path(c, "itu.t.sg17") == ["ITU", "ITU-T", "SG17"]
    assert Catalog.body_path(c, "ietf") == ["IETF"]
    assert c.bib["b-ITU-T X.1252"].body == "itu.t.sg17"
    assert c.bib["b-ITU-T X.1252"].publisher == "SG17"
    assert Catalog.body_of(c, entry_of(c, "trust-nobody")) == nil
    assert Catalog.body_of(c, entry_of(c, "trust-new")) == nil
  end

  @tag isc: 275
  test "ISC-275 the validator refuses a malformed hierarchy" do
    bodies = fn text -> messages(fixture(bodies: "bodies:\n" <> text)) end

    base =
      String.replace(@bodies, ~r/\Abodies:\n/, "") |> String.replace(~r/- id: unused\n.*\z/s, "")

    assert Enum.any?(
             bodies.(base <> "- id: Bad Id\n  name: Bad\n  a5: false\n"),
             &(&1 =~ "id must be")
           )

    assert Enum.any?(
             bodies.(base <> "- id: ietf\n  name: IETF again\n  a5: true\n"),
             &(&1 =~ ~s(body id "ietf" is listed 2 times))
           )

    assert Enum.any?(
             bodies.(base <> "- id: nowhere.child\n  name: Orphan\n"),
             &(&1 =~ ~s(parent "nowhere" is not listed))
           )

    assert Enum.any?(
             bodies.(
               String.replace(
                 base,
                 "- id: ietf\n  name: IETF\n  a5: true\n",
                 "- id: ietf\n  name: IETF\n"
               )
             ),
             &(&1 =~ "a5 must be true or false")
           )

    # a body no source sits at or below
    assert Enum.any?(messages(fixture(bodies: @bodies)), &(&1 =~ "no bibliography entry has"))

    bib = fn text -> messages(fixture(bib: @bib <> text)) end

    assert Enum.any?(
             bib.("- key: b-Lost\n  citation: Lost\n  body: not.listed\n"),
             &(&1 =~ ~s(body "not.listed" is not an id in bodies.yaml))
           )

    assert Enum.any?(
             bib.("- key: b-Both\n  citation: Both\n  body: ietf\n  publisher: IETF\n"),
             &(&1 =~ "body and publisher")
           )

    assert Enum.any?(
             bib.("- key: b-Old\n  citation: Old\n  publisher: Somebody\n"),
             &(&1 =~ "use body")
           )
  end

  @tag isc: 276
  test "ISC-276 the body filter matches the chosen body and everything below it", %{conn: conn} do
    dir = fixture()
    use_dir(dir)
    c = Catalog.build(dir)
    run = fn spec -> ids(Search.run(c, Map.merge(%{"q" => "trust"}, spec))) end

    assert run.(%{"body" => "itu"}) == ["trust-fg", "trust-itur", "trust-sg17"]
    assert run.(%{"body" => "itu.t"}) == ["trust-fg", "trust-sg17"]
    assert run.(%{"body" => "itu.t.sg17"}) == ["trust-sg17"]
    assert run.(%{"body" => "xx"}) == ["trust-agency", "trust-law", "trust-law2"]
    # a name that merely starts the same is no ancestor
    assert run.(%{"body" => "it"}) == []
    # combined with another filter
    assert run.(%{"body" => "itu", "a5" => "no"}) == ["trust-fg"]

    {:ok, view, _} = live(conn, ~p"/search?q=trust")
    view |> form("#search-form", s: %{q: "trust", body: "itu.t"}) |> render_change()
    assert_patch(view, "/search?" <> URI.encode_query([{"body", "itu.t"}, {"q", "trust"}]))
    assert has_element?(view, "article#trust-sg17")
    assert has_element?(view, "article#trust-fg")
    refute has_element?(view, "article#trust-itur")
    refute has_element?(view, "article#trust-ietf")
  end

  @tag isc: 277
  test "ISC-277 the filter lists each body under its parent, cited ones only", %{conn: conn} do
    dir = fixture()
    use_dir(dir)
    c = Catalog.build(dir)

    assert Catalog.bodies(c) ==
             [
               "xx",
               "xx.agency",
               "xx.yy",
               "ietf",
               "itu",
               "itu.r",
               "itu.t",
               "itu.t.fg-one",
               "itu.t.sg17"
             ]

    opts = Catalog.body_options(c)
    assert Enum.map(opts, &elem(&1, 1)) == Catalog.bodies(c)
    label = fn id -> opts |> Enum.find(&(elem(&1, 1) == id)) |> elem(0) end
    assert label.("itu") == "ITU"
    assert String.trim_leading(label.("itu.t.sg17"), " ") == "SG17"
    assert String.length(label.("itu.t.sg17")) > String.length("SG17")
    assert String.length(label.("itu.t.sg17")) > String.length(label.("itu.t")) - 1

    d = doc(conn, ~p"/search")
    values = d |> LazyHTML.query("select[name='s[body]'] option") |> LazyHTML.attribute("value")
    assert values == [""] ++ Catalog.bodies(c)
  end

  @tag isc: 277
  test "ISC-277 siblings are in name order with numbers counted as numbers", %{conn: conn} do
    c = Catalog.build(Path.expand("data/fgtida"))
    sgs = Enum.filter(Catalog.bodies(c), &String.starts_with?(&1, "itu-t.sg"))
    nums = Enum.map(sgs, &(&1 |> String.replace_prefix("itu-t.sg", "") |> String.to_integer()))
    assert length(nums) > 2
    assert nums == Enum.sort(nums)

    d = doc(conn, ~p"/search")
    assert text(d, "label[for='filter-body'], #search-form") =~ "Issuing body"
    refute text(d, "#search-form") =~ "Standards body"
  end

  @tag isc: 278
  test "ISC-278 a5, licence and jurisdiction come from the nearest body that records one" do
    c = Catalog.build(fixture())
    a5 = fn id -> Catalog.a5(c, entry_of(c, id)) end

    assert a5.("trust-sg17") == true
    assert a5.("trust-itur") == true
    assert a5.("trust-fg") == false
    assert a5.("trust-agency") == false
    assert a5.("trust-nobody") == false
    assert a5.("trust-new") == nil

    assert Catalog.licence_of(c, entry_of(c, "trust-sg17")).key == "itu-terms"
    assert Catalog.licence_of(c, entry_of(c, "trust-ietf")) == nil

    assert Catalog.jurisdiction(c, "xx.yy") == "Whyland, Exampleland"
    assert Catalog.jurisdiction(c, "xx.agency") == "Exampleland"
    assert Catalog.jurisdiction(c, "ietf") == nil
  end

  @tag isc: 279
  test "ISC-279 the committed data: a body on every source, one name per body" do
    dir = Path.expand("data/fgtida")
    assert Validator.validate_dir(dir) == []
    c = Catalog.build(dir)

    for b <- c.bib_list do
      assert is_binary(b.body) and Map.has_key?(c.bodies, b.body), "#{b.key} has no listed body"
    end

    {:ok, raw} = FgtidaTerminology.Terms.YamlSafe.load_file(Path.join(dir, "bibliography.yaml"))
    assert Enum.all?(raw, &(not Map.has_key?(&1, "publisher")))

    names = c.bodies |> Map.values() |> Enum.map(&String.downcase(&1.name))
    assert names == Enum.uniq(names)
    refute "eu" in names
    refute "us" in names
    assert Catalog.body_path(c, c.bib["b-ITU-T X.1252"].body) |> hd() == "ITU-T"
  end

  # ---------- issue 11: the legal-text tag

  @tag isc: 280
  test "ISC-280 a legal source puts a badge with its jurisdiction on its definitions", %{
    conn: conn
  } do
    use_dir(fixture())
    d = doc(conn, ~p"/terms/trust")
    assert text(d, "article#trust-law .legal") == "legal text: Exampleland"
    assert text(d, "article#trust-law2 .legal") == "legal text: Whyland, Exampleland"

    {:ok, view, _} = live(conn, ~p"/search?q=trust")

    assert view
           |> element("article#trust-law .legal")
           |> render()
           |> String.replace(~r/<[^>]+>/, "") ==
             "legal text: Exampleland"
  end

  @tag isc: 281
  test "ISC-281 the validator refuses a bad legal value and a legal source with no jurisdiction" do
    bib = fn text -> messages(fixture(bib: @bib <> text)) end

    assert Enum.any?(
             bib.("- key: b-Odd\n  citation: Odd\n  body: xx\n  legal: maybe\n"),
             &(&1 =~ "legal must be true or false")
           )

    assert Enum.any?(
             bib.("- key: b-Nowhere\n  citation: Nowhere\n  body: ietf\n  legal: true\n"),
             &(&1 =~ "no jurisdiction")
           )

    assert Enum.any?(
             bib.("- key: b-Bodiless\n  citation: Bodiless\n  legal: true\n"),
             &(&1 =~ "no jurisdiction")
           )
  end

  @tag isc: 282
  test "ISC-282 the legal filter keeps only definitions from a legal source", %{conn: conn} do
    dir = fixture()
    use_dir(dir)
    c = Catalog.build(dir)
    run = fn spec -> ids(Search.run(c, Map.merge(%{"q" => "trust"}, spec))) end

    assert run.(%{"legal" => "yes"}) == ["trust-law", "trust-law2"]
    assert run.(%{"legal" => "yes", "body" => "xx.yy"}) == ["trust-law2"]
    assert length(run.(%{"legal" => ""})) == 9

    {:ok, view, _} = live(conn, ~p"/search?q=trust")
    view |> form("#search-form", s: %{q: "trust", legal: "yes"}) |> render_change()
    assert_patch(view, "/search?" <> URI.encode_query([{"legal", "yes"}, {"q", "trust"}]))
    assert has_element?(view, "article#trust-law")
    refute has_element?(view, "article#trust-agency")
    refute has_element?(view, "article#trust-new")
  end

  @tag isc: 283
  test "ISC-283 no legal badge without the mark, whatever the body", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/terms/trust")
    # same jurisdiction as a legal source, but not marked
    assert count(d, "article#trust-agency") == 1
    assert count(d, "article#trust-agency .legal") == 0
    assert count(d, "article#trust-ietf .legal") == 0
    assert count(d, "article#trust-new .legal") == 0
    assert count(d, "article .legal") == 2
  end

  # ---------- where the hierarchy shows

  @tag isc: 284
  test "ISC-284 the report's bibliography is grouped by top-level body, in name order" do
    {:ok, r} = Report.build(fixture(), statuses: ["contributed"], clause: 3)
    refs = r.references

    heads = Regex.scan(~r/^([^\n\[ ][^\n]*)\n-+$/m, refs) |> Enum.map(&List.last/1)
    assert heads == ["Exampleland", "IETF", "ITU", "No body recorded"]

    pos = fn s -> :binary.match(refs, s) |> elem(0) end
    assert pos.("Exampleland\n---") < pos.("[b-Law One]")
    assert pos.("[b-Law One]") < pos.("IETF\n----")
    assert pos.("ITU\n---") < pos.("[b-FG One]")
    assert pos.("ITU\n---") < pos.("[b-ITU-T X.1252]")
    assert pos.("[b-FG One]") < pos.("No body recorded")
    assert pos.("No body recorded") < pos.("[b-NoBody]")

    keys = Regex.scan(~r/^\[(b-[^\]]+)\]$/m, refs) |> Enum.map(&List.last/1)
    assert Enum.sort(keys) == Enum.sort(r.keys)
  end

  @tag isc: 284
  test "ISC-284 a group whose bodies carry no ids keeps the flat list" do
    flat = """
    - key: b-ITU-T X.1252
      citation: Recommendation ITU-T X.1252 (04/2021)
      publisher: ITU-T
    - key: b-IETF RFC 1
      citation: IETF RFC 1
      publisher: IETF
    """

    t =
      "term: trust\nslug: trust\nentries:\n" <>
        entry("t1", "b-ITU-T X.1252") <> entry("t2", "b-IETF RFC 1")

    dir = group_dir(group: @group, bib: flat, term: t)

    File.write!(
      Path.join(dir, "bodies.yaml"),
      "bodies:\n- name: IETF\n  a5: true\n- name: ITU-T\n  a5: true\n"
    )

    assert Validator.validate_dir(dir) == []
    {:ok, r} = Report.build(dir, statuses: ["contributed"], clause: 3)
    assert Regex.scan(~r/^[^\n\[ ][^\n]*\n-+$/m, r.references) == []
  end

  @tag isc: 285
  test "ISC-285 the bibliography page shows each source's place and the legal tag", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/bibliography")
    c = Catalog.get()

    assert text(d, "##{c.bib["b-ITU-T X.1252"].anchor} .body-path") == "ITU › ITU-T › SG17"
    assert text(d, "##{c.bib["b-IETF RFC 1"].anchor} .body-path") == "IETF"
    assert count(d, "##{c.bib["b-NoBody"].anchor} .body-path") == 0
    assert text(d, "##{c.bib["b-Law Two"].anchor} .legal") == "legal text: Whyland, Exampleland"
    assert count(d, "##{c.bib["b-Agency"].anchor} .legal") == 0
  end

  @tag isc: 286
  test "ISC-286 CAITS has one row per top-level body and the rows add up", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/caits")

    row = fn id ->
      {text(d, "#body-#{id} .count"),
       LazyHTML.attribute(LazyHTML.query(d, "#body-#{id} a"), "href")}
    end

    assert row.("itu") == {"3", ["/search?body=itu"]}
    assert row.("xx") == {"3", ["/search?body=xx"]}
    assert row.("ietf") == {"1", ["/search?body=ietf"]}
    assert text(d, "#body-itu a") == "ITU"
    assert count(d, "#body-itu-t") == 0
    # 3 + 3 + 1, one new, one with no body: the nine visible entries
    assert text(d, "#body-new .count") == "1"
  end

  @tag isc: 287
  test "ISC-287 the how-to explains levels and the legal tag without judging any law", %{
    conn: conn
  } do
    d = doc(conn, ~p"/howto/filters")
    body = text(d, "main")
    assert body =~ "at any level"
    assert count(d, "#legal") == 1
    legal = text(d, "#legal-text")
    assert legal =~ "jurisdiction"
    assert legal =~ "says nothing about"
    refute legal =~ ~r/\b(better|worse|stricter|weaker|conflict|prefer)/i
    refute body =~ "shows as two choices"
  end

  @tag isc: 289
  test "ISC-289 A.5 and In use are three-button rows, Legal text is a checkbox", %{conn: conn} do
    use_dir(fixture())
    {:ok, view, _} = live(conn, ~p"/search")

    for name <- ~w(a5 use legal) do
      refute has_element?(view, "select[name='s[#{name}]']")
    end

    for {name, values} <- [{"a5", ["", "yes", "no"]}, {"use", ["", "used", "unused"]}] do
      for v <- values do
        assert has_element?(
                 view,
                 "input[type='radio'][name='s[#{name}]'][value='#{v}'][aria-label]"
               )
      end

      assert has_element?(view, "[role='radiogroup'][aria-label] input[name='s[#{name}]']")
    end

    assert has_element?(view, "input[type='checkbox'][name='s[legal]'][value='yes']")
    assert has_element?(view, "label", "Legal texts only")
  end

  @tag isc: 290
  test "ISC-290 the three controls keep their URL parameters and show the choice", %{conn: conn} do
    use_dir(fixture())
    {:ok, view, _} = live(conn, ~p"/search")
    assert has_element?(view, "input[name='s[a5]'][value=''][checked]")
    assert has_element?(view, "input[name='s[use]'][value=''][checked]")
    refute has_element?(view, "input[type='checkbox'][name='s[legal]'][checked]")

    view |> form("#search-form", s: %{a5: "no", use: "unused", legal: "yes"}) |> render_change()
    path = assert_patch(view)
    assert path =~ "a5=no"
    assert path =~ "use=unused"
    assert path =~ "legal=yes"

    {:ok, set, _} = live(conn, ~p"/search?a5=yes&use=used&legal=yes")
    assert has_element?(set, "input[name='s[a5]'][value='yes'][checked]")
    refute has_element?(set, "input[name='s[a5]'][value=''][checked]")
    assert has_element?(set, "input[name='s[use]'][value='used'][checked]")
    assert has_element?(set, "input[type='checkbox'][name='s[legal]'][checked]")

    set |> form("#search-form", s: %{legal: ""}) |> render_change()
    refute assert_patch(set) =~ "legal="
  end

  @tag isc: 292
  test "ISC-292 committed data: ITU-T is a top level and four levels are flat" do
    dir = Path.expand("data/fgtida")
    assert Validator.validate_dir(dir) == []
    c = Catalog.build(dir)
    ids = Map.keys(c.bodies)

    refute "itu" in ids
    assert c.bodies["itu-t"].parent == nil
    assert c.bodies["itu-t.sg17"].parent == "itu-t"
    assert Catalog.body_path(c, "itu-t.sg17") == ["ITU-T", "Study Group 17"]

    for top <- ~w(ieee academic industry reference) do
      assert top in ids
      assert Enum.filter(ids, &String.starts_with?(&1, top <> ".")) == []
    end
  end
end
