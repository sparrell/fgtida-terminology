defmodule FgtidaTerminologyWeb.FiltersTest do
  # Not async: points the app's data_dir at a fixture.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import FgtidaTerminology.TermsFixtures, only: [group_dir: 1, tmp_dir: 1]
  alias FgtidaTerminology.{Catalog, Usage}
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
  - key: b-NoPub
    citation: A source with no publisher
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

  @work_products """
  - id: wp-one
    title: Work product one
    repo: example-org/wp-one
    path: src/doc
  - id: wp-two
    title: Work product two
    file: wp-two.md
  """

  @usage """
  work_products:
  - id: wp-one
    read: example-org/wp-one@abc123 src/doc
    terms:
    - trust-anchor
  - id: wp-two
    read: wp-two.md
  """

  defp fixture(opts \\ []) do
    trust =
      "term: trust\nslug: trust\nentries:\n" <>
        entry("trust-itu", "b-ITU-T X.1252") <>
        entry("trust-ietf", "b-IETF RFC 1") <>
        entry("trust-nopub", "b-NoPub") <> entry("trust-new", "new")

    anchor = "term: trust anchor\nslug: trust-anchor\nentries:\n" <> entry("ta-1", "b-IETF RFC 1")
    entity = "term: entity\nslug: entity\nentries:\n" <> entry("entity-1", "new")

    dir =
      group_dir(
        group: @group,
        bib: @bib,
        term: trust,
        extra: [{"trust-anchor.yaml", anchor}, {"entity.yaml", entity}]
      )

    File.write!(Path.join(dir, "work_products.yaml"), Keyword.get(opts, :wp, @work_products))

    case Keyword.get(opts, :usage, @usage) do
      nil -> :ok
      u -> File.write!(Path.join(dir, "usage.yaml"), u)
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

  @tag isc: 135
  test "ISC-135 the body filter keeps entries whose source has that publisher, combined and in the URL",
       %{conn: conn} do
    use_dir(fixture())
    c = Catalog.get()
    assert Catalog.bodies(c) == ["IETF", "ITU-T"]

    {:ok, view, _} = live(conn, ~p"/search")
    assert has_element?(view, "select[name='s[body]'] option[value='IETF']")

    view |> form("#search-form", s: %{q: "trust", body: "IETF"}) |> render_change()
    path = assert_patch(view)
    assert path =~ "body=IETF"

    {:ok, view2, _} = live(conn, path)
    assert has_element?(view2, "article#trust-ietf")
    assert has_element?(view2, "article#ta-1")
    refute has_element?(view2, "article#trust-itu")

    # combines with another filter: IETF source plus a contribution nobody used
    {:ok, view3, _} = live(conn, ~p"/search?body=IETF&contribution=FG-TIDA-WG0-999")
    refute has_element?(view3, "article#trust-ietf")
  end

  @tag isc: 136
  test "ISC-136 new and publisher-less entries never pass a body filter", %{conn: conn} do
    use_dir(fixture())

    for body <- ["ITU-T", "IETF", "new", "b-NoPub"] do
      {:ok, view, _} = live(conn, "/search?q=trust&body=#{body}")
      refute has_element?(view, "article#trust-nopub"), body
      refute has_element?(view, "article#trust-new"), body
    end

    {:ok, view, _} = live(conn, ~p"/search?q=trust&body=ITU-T")
    assert has_element?(view, "article#trust-itu")
    refute has_element?(view, "article#trust-nopub")
    refute has_element?(view, "article#trust-new")
  end

  @tag isc: 137
  test "ISC-137 the work products list loads with a repo or a file per entry" do
    dir = fixture()
    assert Validator.validate_dir(dir) == []
    c = Catalog.build(dir)

    assert Enum.map(c.work_products, &{&1.id, &1.title}) == [
             {"wp-one", "Work product one"},
             {"wp-two", "Work product two"}
           ]
  end

  @tag isc: 138
  test "ISC-138 the validator refuses malformed work products" do
    bad = [
      {"both", "- id: a\n  title: A\n  repo: o/n\n  file: a.md\n"},
      {"neither", "- id: a\n  title: A\n"},
      {"duplicate", "- id: a\n  title: A\n  file: a.md\n- id: a\n  title: B\n  file: b.md\n"},
      {"repo form", "- id: a\n  title: A\n  repo: \"o/n; rm -rf /\"\n"},
      {"repo url", "- id: a\n  title: A\n  repo: https://github.com/o/n\n"},
      {"file type", "- id: a\n  title: A\n  file: a.docx\n"},
      {"path escape", "- id: a\n  title: A\n  repo: o/n\n  path: ../../etc\n"},
      {"no title", "- id: a\n  file: a.md\n"}
    ]

    for {why, wp} <- bad do
      errs = Validator.validate_dir(fixture(wp: wp, usage: nil))
      assert errs != [], "#{why} was accepted"
      assert Enum.all?(errs, &String.ends_with?(&1.file, "work_products.yaml")), why
    end
  end

  @tag isc: 142
  test "ISC-142 the validator refuses usage naming an unknown work product or term" do
    unknown_wp = "work_products:\n- id: nope\n  read: x.md\n  terms:\n  - trust\n"
    unknown_slug = "work_products:\n- id: wp-two\n  read: x.md\n  terms:\n  - no-such-term\n"

    for u <- [unknown_wp, unknown_slug] do
      errs = Validator.validate_dir(fixture(usage: u))
      assert [%{file: f}] = errs
      assert String.ends_with?(f, "usage.yaml")
    end
  end

  @tag isc: 139
  test "ISC-139 the scan finds terms by the cross-link rules, at document level" do
    c = Catalog.build(fixture())

    assert Usage.scan(c, "The Trust-Anchors list. An ENTITY here. FG-TRUST is a name.") ==
             ["entity", "trust-anchor"]

    assert Usage.scan(c, "Entities and trust.") == ["entity", "trust"]
    assert Usage.scan(c, "nothing relevant") == []

    # a full run over a repo and a file writes slugs and what it read, no positions
    dir = fixture(usage: nil)
    root = tmp_dir("root")
    File.write!(Path.join(root, "wp-two.md"), "A trust anchor only.")

    git = fn
      ["clone", "--depth", "1", "--quiet", "https://github.com/example-org/wp-one.git", dest] ->
        File.mkdir_p!(Path.join(dest, "src/doc"))
        File.write!(Path.join(dest, "src/doc/a.rst"), "Trust between entities.")
        File.write!(Path.join(dest, "src/doc/b.py"), "trust anchor")
        File.write!(Path.join(dest, "README.md"), "trust anchor outside the path")
        {"", 0}

      ["-C", _dest, "rev-parse", "HEAD"] ->
        {"abc123\n", 0}
    end

    assert {:ok, _} = Usage.run(dir, git: git, root: root, cache: tmp_dir("cache"))
    {:ok, u} = FgtidaTerminology.Terms.YamlSafe.load_file(Path.join(dir, "usage.yaml"))

    assert u["work_products"] == [
             %{
               "id" => "wp-one",
               "read" => "example-org/wp-one@abc123 src/doc",
               "terms" => ["entity", "trust"]
             },
             %{"id" => "wp-two", "read" => "wp-two.md", "terms" => ["trust-anchor"]}
           ]

    refute File.read!(Path.join(dir, "usage.yaml")) =~ ~r/line|page|clause/
    assert Validator.validate_dir(dir) == []
  end

  @tag isc: 141
  test "ISC-141 git runs with an argument list against github only; a failure keeps the old usage" do
    dir = fixture()
    before = File.read!(Path.join(dir, "usage.yaml"))
    me = self()

    git = fn args ->
      send(me, {:git, args})
      {"fatal: repository not found", 128}
    end

    assert {:error, msgs} = Usage.run(dir, git: git, root: tmp_dir("root"), cache: tmp_dir("c"))
    assert Enum.any?(msgs, &(&1 =~ "wp-one"))
    assert Enum.any?(msgs, &(&1 =~ "wp-two"))
    assert File.read!(Path.join(dir, "usage.yaml")) == before

    assert_received {:git, args}
    assert is_list(args) and Enum.all?(args, &is_binary/1)
    assert Enum.any?(args, &String.starts_with?(&1, "https://github.com/example-org/wp-one"))

    # a malformed repo never reaches git
    evil = "- id: a\n  title: A\n  repo: \"o/n --upload-pack=touch /tmp/x\"\n"
    dir2 = fixture(wp: evil, usage: nil)
    assert {:error, _} = Usage.run(dir2, git: git, root: tmp_dir("r"), cache: tmp_dir("c"))
    refute_received {:git, _}
  end

  @tag isc: 140
  test "ISC-140 the used-in filter keeps the terms a work product uses, combined and in the URL",
       %{conn: conn} do
    use_dir(fixture())
    {:ok, view, _} = live(conn, ~p"/search")

    assert has_element?(
             view,
             "select[name='s[used_in]'] option[value='wp-one']",
             "Work product one"
           )

    view |> form("#search-form", s: %{used_in: "wp-one"}) |> render_change()
    path = assert_patch(view)
    assert path =~ "used_in=wp-one"

    {:ok, view2, _} = live(conn, path)
    assert has_element?(view2, "article#ta-1")
    refute has_element?(view2, "article#trust-itu")
    refute has_element?(view2, "article#entity-1")

    # combined with the query and the body filter
    {:ok, view3, _} = live(conn, ~p"/search?q=trust&used_in=wp-one&body=ITU-T")
    refute has_element?(view3, "article#ta-1")

    # a work product that uses nothing shows nothing
    {:ok, view4, _} = live(conn, ~p"/search?used_in=wp-two")
    refute has_element?(view4, "article")
  end

  @tag isc: 143
  test "ISC-143 the filters how-to is listed and says where the data comes from", %{conn: conn} do
    assert conn |> get(~p"/howto") |> html_response(200) =~ ~s(href="/howto/filters")

    text =
      conn
      |> get(~p"/howto/filters")
      |> html_response(200)
      |> LazyHTML.from_document()
      |> LazyHTML.text()

    for s <- [
          "How the search filters work",
          "bodies.yaml",
          "most recent baseline or current text",
          "work_products.yaml",
          "mix terms.usage",
          "does not say on which\n      page"
        ] do
      assert String.replace(text, ~r/\s+/, " ") =~ String.replace(s, ~r/\s+/, " "), s
    end
  end
end
