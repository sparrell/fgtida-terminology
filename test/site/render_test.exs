defmodule FgtidaTerminologyWeb.RenderTest do
  use ExUnit.Case, async: true

  alias FgtidaTerminology.{Catalog, SiteFixtures}
  alias FgtidaTerminologyWeb.Rst

  setup_all do
    {:ok, c: Catalog.build(SiteFixtures.dir())}
  end

  defp html(c, slug, id) do
    {_s, e} = c.by_entry_id[id]
    Rst.render(e.text, catalog: c, self: slug, see: e.see) |> Phoenix.HTML.safe_to_string()
  end

  @tag isc: 41
  test "ISC-41 longest match first, never a self-link", %{c: c} do
    h = html(c, "trust", "trust-1")
    # "trust anchor" is one link, not "trust" + "anchor"
    assert h =~ ~s(<a class="termlink" href="/terms/trust-anchor">trust anchor</a>)
    # the term's own name stays plain text
    refute h =~ ~r/<a[^>]*>Trust<\/a>/
    refute h =~ ~s(href="/terms/trust")
    # a plural of the term itself is still the term itself: no link, not even to "trust"
    h2 = html(c, "trust-anchor", "trust-anchor-2")
    assert h2 =~ "Trust anchors are listed"
    refute h2 =~ "termlink"
    # case-insensitive match keeps the source's casing
    assert h =~ ~s(>Entity</a>)
  end

  @tag isc: 69
  test "ISC-69 an -ies plural links to its -y term", %{c: c} do
    assert html(c, "trust-anchor", "trust-anchor-1") =~
             ~s(href="/terms/entity#entity-1">entities</a>)
  end

  @tag isc: 73
  test "ISC-73 a hyphen joins words", %{c: c} do
    r = fn t ->
      Rst.render(t, catalog: c, self: "x", see: %{}) |> Phoenix.HTML.safe_to_string()
    end

    # never from inside a hyphenated word (like "EAI" in "FG-EAI")
    refute r.("Within FG-entity and trust-based work.") =~ "termlink"
    refute r.("A pre-trust step.") =~ "termlink"
    # a multi-word term matches its hyphenated form, whole
    assert r.("A trust-anchor key.") =~
             ~s(<a class="termlink" href="/terms/trust-anchor">trust-anchor</a>)

    # a hyphen used as a dash, with spaces, still leaves the word linkable
    assert r.("Some - trust - here.") =~ ~s(>trust</a>)
  end

  @tag isc: 72
  test "ISC-72 terms inside emphasis link; literals never do", %{c: c} do
    r = fn t, self ->
      Rst.render(t, catalog: c, self: self, see: %{}) |> Phoenix.HTML.safe_to_string()
    end

    assert r.("Compare *trust anchor* here.", "entity") =~
             ~s(<em><a class="termlink" href="/terms/trust-anchor">trust anchor</a></em>)

    assert r.("A **trust** rule.", "entity") =~
             ~s(<strong><a class="termlink" href="/terms/trust#trust-1">trust</a></strong>)

    # never a self-link inside emphasis either
    refute r.("See *entity* here.", "entity") =~ "termlink"
    assert r.("Use ``trust`` as is.", "entity") == "Use <code>trust</code> as is."
  end

  @tag isc: 68
  test "ISC-68 an editor's note shows one label, not two" do
    alias FgtidaTerminologyWeb.TermComponents, as: T

    for n <- [
          "[Editor’s Note] Same text.",
          "Editor's note: Same text.",
          "[Editor's Note]: Same text."
        ],
        do: assert(T.strip_editor_marker(n) == "Same text.", n)

    assert T.strip_editor_marker("NOTE – the editor's note is later.") ==
             "NOTE – the editor's note is later."
  end

  @tag isc: 42
  test "ISC-42 a script tag in a definition renders as text", %{c: c} do
    h = html(c, "trust", "trust-1")
    refute h =~ "<script"
    assert h =~ "&lt;script&gt;alert(1)&lt;/script&gt;"
    assert h =~ "<strong>firm</strong>"
  end

  @tag isc: 62
  test "ISC-62 a [b-...] reference links to its bibliography entry", %{c: c} do
    h = html(c, "trust", "trust-1")
    assert h =~ ~s(<a class="bibref" href="/bibliography#bib-b-itu-t-x-1252">[b-ITU-T X.1252]</a>)
  end

  @tag isc: 63
  test "ISC-63 one definition links to it, several link to the term page, see overrides", %{c: c} do
    # entity has one visible definition: link straight to it
    assert html(c, "trust", "trust-1") =~ ~s(href="/terms/entity#entity-1">Entity</a>)
    # trust anchor has two: link to the term page
    assert html(c, "trust", "trust-1") =~ ~s(href="/terms/trust-anchor">trust anchor</a>)
    # trust has one visible (the other is rejected), so a plain mention goes to that definition
    assert html(c, "trust-anchor", "trust-anchor-1") =~ ~s(href="/terms/trust#trust-1">trust</a>)
    # entity's see override sends "trust" to trust-anchor-2 instead
    assert html(c, "entity", "entity-1") =~
             ~s(href="/terms/trust-anchor#trust-anchor-2">trust</a>)
  end
end
