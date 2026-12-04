defmodule FgtidaTerminologyWeb.PagesTest do
  # Not async: points the app's data_dir at a fixture for the fixture-based tests.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  alias FgtidaTerminology.{Catalog, Search, SiteFixtures}

  describe "committed FG-TIDA data" do
    @tag isc: 40
    test "ISC-40 searching trust lists every non-hidden trust definition with its labels", %{
      conn: conn
    } do
      c = Catalog.get()
      trust = c.by_slug["trust"]
      {:ok, view, html} = live(conn, ~p"/search?q=trust")

      for e <- Catalog.visible(trust.entries) do
        assert has_element?(view, "article##{e.id}"), "missing #{e.id}"
        assert has_element?(view, "article##{e.id} .entry-status", e.status)
        assert has_element?(view, "article##{e.id} .origin")

        assert has_element?(
                 view,
                 "article##{e.id} .attribution",
                 hd(e.attributions)["contributor"]
               )
      end

      # the exact term comes first
      [first | _] =
        Regex.scan(~r/<h2[^>]*>.*?href="\/terms\/([^"]+)"/s, html, capture: :all_but_first)

      assert first == ["trust"]
    end

    @tag isc: 60
    test "ISC-60 filters combine with the query and live in the URL", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/search")

      view
      |> form("#search-form", s: %{q: "trust", source: "b-ISO/IEC 24028"})
      |> render_change()

      path = assert_patch(view)
      assert path =~ "q=trust"
      assert path =~ "source=b-ISO%2FIEC+24028"

      assert has_element?(view, "article#trust-iso-iec-24028")
      refute has_element?(view, "article#trust-xstr-trust-2026")

      # the same URL opened fresh gives the same result
      {:ok, view2, _} = live(conn, path)
      assert has_element?(view2, "article#trust-iso-iec-24028")
      refute has_element?(view2, "article#trust-xstr-trust-2026")

      # a contribution that brought no trust definition empties it
      {:ok, view3, _} =
        live(conn, ~p"/search?q=trust&contribution=FG-TIDA-WG0-046&source=b-ISO/IEC 24028")

      refute has_element?(view3, "article#trust-iso-iec-24028")
    end

    @tag isc: 64
    test "ISC-64 the query is capped and matched as plain text", %{conn: conn} do
      assert String.length(Search.params(%{"q" => String.duplicate("a", 500)})["q"]) == 200
      # regex metacharacters are literal: no crash, and ".*" does not match everything
      {:ok, view, _} = live(conn, ~p"/search?q=.*(")
      assert has_element?(view, "#result-count", "0 entries")
      html = render(view)
      assert html =~ ~s(maxlength="200")
    end

    test "the bibliography page lists every source with an anchor", %{conn: conn} do
      html = conn |> get(~p"/bibliography") |> html_response(200)
      assert html =~ "<h1"
      assert html =~ ~s(id="bib-b-iso-iec-24028")
    end

    @tag isc: 67
    test "ISC-67 the site labels a missing citation and its inline reference still links", %{
      conn: conn
    } do
      bib = conn |> get(~p"/bibliography") |> html_response(200)
      doc = LazyHTML.from_document(bib)
      assert LazyHTML.query(doc, "#bib-b-nist .missing") |> LazyHTML.text() =~ "citation missing"

      term = build_conn() |> get(~p"/terms/zero-trust") |> html_response(200)
      assert term =~ ~s(href="/bibliography#bib-b-nist">[b-NIST]</a>)
    end

    test "an unknown term is a 404", %{conn: conn} do
      assert conn |> get(~p"/terms/no-such-term") |> html_response(404)
    end
  end

  describe "fixture data" do
    setup do
      old = Application.get_env(:fgtida_terminology, :data_dir)
      Application.put_env(:fgtida_terminology, :data_dir, SiteFixtures.dir())

      on_exit(fn ->
        if old,
          do: Application.put_env(:fgtida_terminology, :data_dir, old),
          else: Application.delete_env(:fgtida_terminology, :data_dir)
      end)
    end

    @tag isc: 61
    test "ISC-61 a term page shows visible entries with labels and hides the rest in a collapsed section",
         %{conn: conn} do
      html = conn |> get(~p"/terms/trust") |> html_response(200)
      doc = LazyHTML.from_document(html)
      q = &LazyHTML.query(doc, &1)

      assert Enum.count(q.("main > div > div > article#trust-1")) == 1
      assert q.("article#trust-1 .entry-status") |> LazyHTML.text() =~ "contributed"

      assert q.("article#trust-1 .origin") |> LazyHTML.attribute("href") == [
               "/bibliography#bib-b-itu-t-x-1252"
             ]

      assert q.("article#trust-1 .attribution") |> LazyHTML.text() =~
               "Duncan Sparrell, sFractal Consulting, FG-TIDA-WG0-047"

      # the rejected entry is only inside the closed <details>, never in the visible grid
      assert Enum.count(q.("details#hidden-entries article#trust-old")) == 1
      assert Enum.count(q.("main > div > div > article#trust-old")) == 0
      assert LazyHTML.attribute(q.("details#hidden-entries"), "open") == []
    end

    @tag isc: 62
    test "ISC-62 origin badges link to bibliography anchors that exist", %{conn: conn} do
      term = conn |> get(~p"/terms/trust") |> html_response(200)
      bib = build_conn() |> get(~p"/bibliography") |> html_response(200)

      for [anchor] <- Regex.scan(~r{href="/bibliography#([^"]+)"}, term, capture: :all_but_first) do
        assert bib =~ ~s(id="#{anchor}"), "bibliography lacks ##{anchor}"
      end
    end

    @tag isc: 70
    test "ISC-70 notes cross-link terms by the definition rules", %{conn: conn} do
      doc = conn |> get(~p"/terms/entity") |> html_response(200) |> LazyHTML.from_document()
      notes = LazyHTML.query(doc, "article#entity-1 .notes") |> LazyHTML.to_html()
      # longest match; a term with several definitions links to its term page
      assert notes =~ ~s(<a class="termlink" href="/terms/trust-anchor">trust anchor</a>)
      # no self-link: "entity" in its own term's note stays plain
      refute notes =~ ~s(href="/terms/entity)
      # the see override applies inside an editor's note too
      assert notes =~ ~s(href="/terms/trust-anchor#trust-anchor-2">trust</a>)
    end

    @tag isc: 65
    test "ISC-65 only http(s) bibliography URLs become links", %{conn: conn} do
      html = conn |> get(~p"/bibliography") |> html_response(200)
      assert html =~ ~s(href="https://www.itu.int/rec/T-REC-X.1252")
      refute html =~ ~s(href="javascript:)
      assert html =~ "javascript:alert(1)"
    end
  end
end
