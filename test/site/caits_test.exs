defmodule FgtidaTerminologyWeb.CaitsTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  alias FgtidaTerminology.Catalog

  defp doc(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()
  defp text(d), do: d |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
  defp hrefs(d, sel), do: d |> LazyHTML.query(sel) |> LazyHTML.attribute("href")

  @tag isc: 145
  test "ISC-145 CAITS is labelled a proposed, unapproved work item published ahead of approval",
       %{conn: conn} do
    d = doc(conn, ~p"/caits")
    t = text(d)

    assert LazyHTML.query(d, "h1") |> LazyHTML.text() =~
             "CAITS: the Collaboration on AI Trust Standards"

    assert t =~ "proposed work item"
    assert t =~ "does not exist yet"
    assert t =~ "has not been approved"
    assert t =~ "published ahead of that approval"
    refute t =~ ~r/CAISS/i
    # no claim the About pages do not make
    refute t =~ ~r/Terms of Reference/i
    refute t =~ ~r/(agreed|approved) by (WG0|FG-TIDA|the Focus Group)/i
  end

  @tag isc: 146
  test "ISC-146 bodies with counts and filter links; counts add up to the default view", %{
    conn: conn
  } do
    c = Catalog.get()
    d = doc(conn, ~p"/caits")
    visible = for t <- c.terms, e <- Catalog.visible(t.entries), do: e

    rows =
      for body <- Catalog.bodies(c), Catalog.root(c, body) == body do
        # a top-level body counts every entry at or below it (ISC-286)
        n =
          Enum.count(visible, fn e ->
            b = Catalog.body_of(c, e)
            b != nil and Catalog.under?(c, b, body)
          end)

        id = "body-" <> FgtidaTerminology.Terms.Store.slugify(body)
        row = LazyHTML.query(d, "##{id}")
        assert Enum.count(row) == 1, "no row for #{body}"
        assert LazyHTML.text(LazyHTML.query(row, ".count")) |> String.trim() == "#{n}", body

        assert hrefs(row, "a") == ["/search?" <> URI.encode_query(%{"body" => body})]
        n
      end

    new = Enum.count(visible, &(&1.origin == "new"))
    none = Enum.count(visible, &(&1.origin != "new" and Catalog.body_of(c, &1) == nil))
    assert LazyHTML.text(LazyHTML.query(d, "#body-new .count")) |> String.trim() == "#{new}"
    assert LazyHTML.text(LazyHTML.query(d, "#body-none .count")) |> String.trim() == "#{none}"
    assert Enum.sum(rows) + new + none == length(visible)

    assert LazyHTML.text(LazyHTML.query(d, "#body-total .count")) |> String.trim() ==
             "#{length(visible)}"
  end

  @tag isc: 147
  test "ISC-147 work products with term counts and used-in links", %{conn: conn} do
    c = Catalog.get()
    d = doc(conn, ~p"/caits")
    wps = Catalog.scanned_work_products(c)
    assert wps != []

    for wp <- wps do
      row = LazyHTML.query(d, "#wp-#{wp.id}")
      assert LazyHTML.text(row) =~ wp.title
      n = MapSet.size(c.usage[wp.id])
      assert LazyHTML.text(LazyHTML.query(row, ".count")) |> String.trim() == "#{n}"
      assert hrefs(row, "a") == ["/search?used_in=#{wp.id}"]
    end
  end

  @tag isc: 148
  test "ISC-148 linked from home, About and the CITS page; links back to both", %{conn: conn} do
    for path <- ["/", "/about", "/about/cits"] do
      assert "/caits" in hrefs(doc(conn, path), "main a"), "no /caits link on #{path}"
    end

    out = hrefs(doc(conn, ~p"/caits"), "main a")
    assert "/about/cits" in out
    assert "https://www.itu.int/en/ITU-T/extcoop/cits/Pages/default.aspx" in out
  end
end
