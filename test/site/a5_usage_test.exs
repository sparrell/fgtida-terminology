defmodule FgtidaTerminologyWeb.A5UsageTest do
  # Issues 6 and 7: A.5 status and licence of a source; used and unused terms; a replaced definition.
  # Not async: points the app's data_dir at a fixture.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import FgtidaTerminology.TermsFixtures, only: [group_dir: 1]
  alias FgtidaTerminology.Catalog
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
    publisher: ITU-T
  - key: b-IETF RFC 1
    citation: IETF RFC 1
    publisher: IETF
  - key: b-Acme
    citation: An Acme paper
    publisher: Acme
  - key: b-Unlisted
    citation: A source from a body nobody recorded
    publisher: Nobody Recorded
  - key: b-NoPub
    citation: A source with no publisher
  """

  @bodies """
  a5_list:
    url: "https://www.itu.int/en/ITU-T/extcoop/Pages/sdo.aspx"
    read: "2026-12-07"
  bodies:
  - name: IETF
    a5: true
    note: TSAG-R21 (1998-09)
    licence: ietf-trust
  - name: ITU-T
    a5: true
  - name: Acme
    a5: false
  """

  @licences """
  - key: ietf-trust
    name: IETF Trust Legal Provisions
    url: "https://trustee.ietf.org/documents/trust-legal-provisions/"
    allows: Quoting with attribution.
  """

  @work_products """
  - id: wp-one
    title: Work product one
    repo: example-org/wp-one
  - id: wp-two
    title: Work product two
    file: wp-two.md
  """

  @usage """
  work_products:
  - id: wp-one
    read: example-org/wp-one@abc123
    terms:
    - trust-anchor
  - id: wp-two
    read: wp-two.md
    terms:
    - trust-anchor
  """

  defp entry(id, origin, opts \\ []) do
    status = Keyword.get(opts, :status, "contributed")
    extra = Keyword.get(opts, :extra, "")

    """
    - id: #{id}
      kind: definition
      text: "Text of #{id}."
      origin: #{origin}
      status: #{status}
    #{extra}  attributions:
      - contributor: Duncan Sparrell
        organization: sFractal Consulting
        date: "2026-11-23"
        contribution: FG-TIDA-WG0-047
      status_history:
      - status: #{status}
        date: "2026-11-23"
        by: FG-TIDA-WG0-047
    """
  end

  defp fixture(opts \\ []) do
    old = Keyword.get(opts, :old, "  superseded_by: trust-itu\n")

    trust =
      "term: trust\nslug: trust\nentries:\n" <>
        entry("trust-itu", "b-ITU-T X.1252") <>
        entry("trust-ietf", "b-IETF RFC 1") <>
        entry("trust-acme", "b-Acme") <>
        entry("trust-unlisted", "b-Unlisted") <>
        entry("trust-nopub", "b-NoPub") <>
        entry("trust-new", "new") <>
        entry("trust-old", "b-IETF RFC 1",
          status: Keyword.get(opts, :old_status, "superseded"),
          extra: old
        )

    anchor = "term: trust anchor\nslug: trust-anchor\nentries:\n" <> entry("ta-1", "b-IETF RFC 1")

    dir =
      group_dir(group: @group, bib: @bib, term: trust, extra: [{"trust-anchor.yaml", anchor}])

    File.write!(Path.join(dir, "work_products.yaml"), @work_products)
    File.write!(Path.join(dir, "usage.yaml"), @usage)

    for {file, default} <- [{"bodies.yaml", @bodies}, {"licences.yaml", @licences}] do
      case Keyword.get(opts, String.to_atom(Path.rootname(file)), default) do
        nil -> :ok
        text -> File.write!(Path.join(dir, file), text)
      end
    end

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
  defp text(d, sel), do: d |> LazyHTML.query(sel) |> LazyHTML.text() |> String.trim()
  defp messages(dir), do: Enum.map(Validator.validate_dir(dir), & &1.message)

  # ---------- issue 6: A.5 status

  @tag isc: 243
  test "ISC-243 bodies.yaml gives each publisher's a5 value, inherited by its documents" do
    c = Catalog.build(fixture())
    assert Validator.validate_dir(c.dir) == []

    assert c.a5_list == %{
             url: "https://www.itu.int/en/ITU-T/extcoop/Pages/sdo.aspx",
             read: "2026-12-07"
           }

    {_, ietf} = c.by_entry_id["trust-ietf"]
    {_, ta} = c.by_entry_id["ta-1"]
    {_, acme} = c.by_entry_id["trust-acme"]
    assert Catalog.a5(c, ietf) == true
    assert Catalog.a5(c, ta) == true
    assert Catalog.a5(c, acme) == false

    # the file is optional
    assert Validator.validate_dir(fixture(bodies: nil, licences: nil)) == []
  end

  @tag isc: 244
  test "ISC-244 the validator refuses malformed bodies" do
    bad = fn bodies -> messages(fixture(bodies: "bodies:\n" <> bodies)) end

    assert Enum.any?(bad.("- a5: true\n"), &(&1 =~ "name is required"))
    assert Enum.any?(bad.("- name: IETF\n  a5: maybe\n"), &(&1 =~ "a5 must be true or false"))
    assert Enum.any?(bad.("- name: IETF\n"), &(&1 =~ "a5 must be true or false"))

    assert Enum.any?(
             bad.("- name: IETF\n  a5: true\n- name: IETF\n  a5: false\n"),
             &(&1 =~ "listed 2 times")
           )

    assert Enum.any?(
             bad.("- name: Nowhere\n  a5: true\n"),
             &(&1 =~ "no bibliography entry has publisher")
           )

    assert Enum.any?(
             bad.("- name: IETF\n  a5: true\n  licence: no-such\n"),
             &(&1 =~ "is not a key in licences.yaml")
           )

    assert Enum.any?(messages(fixture(bodies: "- name: IETF\n")), &(&1 =~ "must be a mapping"))
  end

  @tag isc: 245
  test "ISC-245 a sourced entry's card says A.5 yes or no, on the term page and in search", %{
    conn: conn
  } do
    use_dir(fixture())
    d = doc(conn, ~p"/terms/trust")
    assert text(d, "article#trust-itu .a5") == "A.5: yes"
    assert text(d, "article#trust-ietf .a5") == "A.5: yes"
    assert text(d, "article#trust-acme .a5") == "A.5: no"

    {:ok, view, _} = live(conn, ~p"/search?q=trust")
    assert view |> element("article#trust-ietf .a5") |> render() =~ "A.5: yes"
    assert view |> element("article#trust-acme .a5") |> render() =~ "A.5: no"
  end

  @tag isc: 246
  test "ISC-246 a new entry shows no A.5 flag", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/terms/trust")
    assert Enum.count(LazyHTML.query(d, "article#trust-new")) == 1
    assert Enum.count(LazyHTML.query(d, "article#trust-new .a5")) == 0
  end

  @tag isc: 257
  test "ISC-257 a missing or unrecorded publisher shows A.5 no", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/terms/trust")
    assert text(d, "article#trust-nopub .a5") == "A.5: no"
    assert text(d, "article#trust-unlisted .a5") == "A.5: no"

    # with no bodies.yaml at all, nothing is qualified
    use_dir(fixture(bodies: nil, licences: nil))
    d = doc(conn, ~p"/terms/trust")
    assert text(d, "article#trust-ietf .a5") == "A.5: no"
  end

  @tag isc: 247
  test "ISC-247 the A.5 filter narrows results and is carried in the URL", %{conn: conn} do
    use_dir(fixture())
    {:ok, view, _} = live(conn, ~p"/search")
    assert has_element?(view, "input[type='radio'][name='s[a5]'][value='yes']")
    assert has_element?(view, "input[type='radio'][name='s[a5]'][value='no']")

    view |> form("#search-form", s: %{q: "trust", a5: "yes"}) |> render_change()
    path = assert_patch(view)
    assert path =~ "a5=yes"

    {:ok, yes, _} = live(conn, path)
    assert has_element?(yes, "article#trust-itu")
    assert has_element?(yes, "article#trust-ietf")
    refute has_element?(yes, "article#trust-acme")
    refute has_element?(yes, "article#trust-nopub")
    refute has_element?(yes, "article#trust-new")

    {:ok, no, _} = live(conn, ~p"/search?q=trust&a5=no")
    assert has_element?(no, "article#trust-acme")
    assert has_element?(no, "article#trust-nopub")
    assert has_element?(no, "article#trust-unlisted")
    refute has_element?(no, "article#trust-ietf")
    refute has_element?(no, "article#trust-new")

    # combines with another filter
    {:ok, both, _} = live(conn, ~p"/search?a5=yes&body=IETF")
    assert has_element?(both, "article#trust-ietf")
    refute has_element?(both, "article#trust-itu")
  end

  # ---------- issue 6: licences

  @tag isc: 248
  test "ISC-248 the validator refuses malformed licences" do
    bad = fn text -> messages(fixture(licences: text, bodies: nil)) end

    assert Enum.any?(bad.("- name: X\n"), &(&1 =~ "key is required"))
    assert Enum.any?(bad.("- key: x\n"), &(&1 =~ "name is required"))

    assert Enum.any?(
             bad.("- key: x\n  name: X\n- key: x\n  name: Y\n"),
             &(&1 =~ "listed 2 times")
           )

    assert Enum.any?(
             bad.("- key: x\n  name: X\n  url: \"javascript:alert(1)\"\n"),
             &(&1 =~ "url must be http(s)")
           )

    assert Enum.any?(bad.("key: x\n"), &(&1 =~ "must be a list"))
  end

  @tag isc: 249
  test "ISC-249 /licences lists every licence by name", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/licences")
    assert text(d, "main h1") == "Licences"
    li = LazyHTML.query(d, "li#licence-ietf-trust")
    assert LazyHTML.text(li) =~ "IETF Trust Legal Provisions"
    assert LazyHTML.text(li) =~ "Quoting with attribution."

    assert LazyHTML.query(li, "a") |> LazyHTML.attribute("href") == [
             "https://trustee.ietf.org/documents/trust-legal-provisions/"
           ]

    # no licences recorded: the page says so
    use_dir(fixture(licences: nil, bodies: nil))
    assert conn |> get(~p"/licences") |> html_response(200) =~ "No licence is recorded yet"
  end

  @tag isc: 258
  test "ISC-258 a card shows a licence only when the source's body records one", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/terms/trust")
    a = LazyHTML.query(d, "article#trust-ietf a.licence")
    assert LazyHTML.attribute(a, "href") == ["/licences#licence-ietf-trust"]
    assert LazyHTML.text(a) =~ "IETF Trust Legal Provisions"

    for id <- ~w(trust-itu trust-acme trust-nopub trust-new) do
      assert Enum.count(LazyHTML.query(d, "article##{id} a.licence")) == 0, id
    end
  end

  @tag isc: 250
  test "ISC-250 the committed bodies.yaml marks the publishers ITU-T may already reference" do
    dir = Path.expand("data/fgtida")
    assert Validator.validate_dir(dir) == []
    c = Catalog.build(dir)

    # the bodies that record a yes themselves; the bodies below them inherit it
    assert c.bodies |> Enum.filter(fn {_, b} -> b.a5 end) |> Enum.map(&elem(&1, 0)) |> Enum.sort() ==
             ["ieee", "ietf", "iso", "itu-t", "omg", "us.nist", "w3c"]

    for {key, want} <- [
          {"b-ITU-T X.1252", true},
          {"b-FG-TIDA-WG2-005", true},
          {"b-NIST SP 800-207", true},
          {"b-CNSSI 4009", false},
          {"b-EU AI Act", false}
        ] do
      assert Catalog.a5(c, %{origin: key}) == want, key
    end

    assert c.a5_list.url == "https://www.itu.int/en/ITU-T/extcoop/Pages/sdo.aspx"
    assert c.a5_list.read == "2026-12-07"
  end

  @tag isc: 251
  test "ISC-251 the filters how-to says where the A.5 flag comes from", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/howto/filters")
    t = text(d, "main") |> String.replace(~r/\s+/, " ")
    assert t =~ "ITU-T A.5"
    assert t =~ "list of organizations"
    assert t =~ "2026-12-07"
    assert t =~ "ISO and IEC count as qualified"

    assert "https://www.itu.int/en/ITU-T/extcoop/Pages/sdo.aspx" in (LazyHTML.query(d, "main a")
                                                                     |> LazyHTML.attribute("href"))
  end

  # ---------- issue 7: used and unused, superseded

  @tag isc: 252
  test "ISC-252 a term page says which work products use the term, or Unused", %{conn: conn} do
    use_dir(fixture())
    used = doc(conn, ~p"/terms/trust-anchor") |> text("#term-use")
    assert used =~ "Used in"
    assert used =~ "Work product one"
    assert used =~ "Work product two"

    assert doc(conn, ~p"/terms/trust") |> text("#term-use") == "Unused"
  end

  @tag isc: 253
  test "ISC-253 search headings carry used or unused", %{conn: conn} do
    use_dir(fixture())
    {:ok, view, _} = live(conn, ~p"/search?q=trust")
    d = view |> render() |> LazyHTML.from_fragment()

    marks =
      for r <- LazyHTML.query(d, ".term-result"), into: %{} do
        {r |> LazyHTML.query("h2 a") |> LazyHTML.text() |> String.trim(),
         r |> LazyHTML.query("h2 .term-use") |> LazyHTML.text() |> String.trim()}
      end

    assert marks == %{"trust" => "unused", "trust anchor" => "used"}
  end

  @tag isc: 254
  test "ISC-254 the In use filter narrows results and is carried in the URL", %{conn: conn} do
    use_dir(fixture())
    {:ok, view, _} = live(conn, ~p"/search")
    view |> form("#search-form", s: %{use: "unused"}) |> render_change()
    path = assert_patch(view)
    assert path =~ "use=unused"

    {:ok, unused, _} = live(conn, path)
    assert has_element?(unused, "article#trust-itu")
    refute has_element?(unused, "article#ta-1")

    {:ok, used, _} = live(conn, ~p"/search?use=used")
    assert has_element?(used, "article#ta-1")
    refute has_element?(used, "article#trust-itu")

    # combines with the query
    {:ok, none, _} = live(conn, ~p"/search?use=used&q=nothing-matches-this")
    refute has_element?(none, "article#ta-1")
  end

  @tag isc: 255
  test "ISC-255 the validator checks superseded_by" do
    assert messages(fixture()) == []

    assert Enum.any?(
             messages(fixture(old_status: "contributed")),
             &(&1 =~ "superseded_by needs the status superseded")
           )

    for target <- ["ta-1", "no-such-entry", "trust-old"] do
      assert Enum.any?(
               messages(fixture(old: "  superseded_by: #{target}\n")),
               &(&1 =~ "superseded_by must name another entry of the same term")
             ),
             target
    end
  end

  @tag isc: 256
  test "ISC-256 a superseded entry's card links to the entry that replaced it", %{conn: conn} do
    use_dir(fixture())
    d = doc(conn, ~p"/terms/trust")
    p = LazyHTML.query(d, "article#trust-old .superseded-by")
    assert LazyHTML.text(p) =~ "Superseded by"
    assert LazyHTML.query(p, "a") |> LazyHTML.attribute("href") == ["/terms/trust#trust-itu"]
    assert Enum.count(LazyHTML.query(d, "article#trust-itu .superseded-by")) == 0
  end
end
