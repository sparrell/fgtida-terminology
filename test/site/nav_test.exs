defmodule FgtidaTerminologyWeb.NavTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  defp doc(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()

  @pages ["/", "/search", "/bibliography", "/terms/trust", "/howto", "/about", "/signin"]

  @tag isc: 181
  test "ISC-181 every header links /propose under the one word Contribute", %{conn: conn} do
    for path <- @pages do
      d = doc(conn, path)
      a = LazyHTML.query(d, "header nav a[href='/propose']")
      assert Enum.count(a) == 1, path
      assert a |> LazyHTML.text() |> String.trim() == "Contribute", path
      nav = LazyHTML.query(d, "header nav a") |> LazyHTML.attribute("href")
      assert nav == ~w(/search /bibliography /howto /propose), path
    end
  end

  @tag isc: 259
  test "ISC-259 the home page card and the how-to link to /propose say Contribute", %{conn: conn} do
    card = doc(conn, "/") |> LazyHTML.query("#features a[href='/propose']") |> LazyHTML.text()
    assert card =~ "Contribute"
    refute card =~ "term[src]"

    for a <- doc(conn, "/howto/proposing-terms") |> LazyHTML.query("main a[href='/propose']") do
      assert a |> LazyHTML.text() |> String.trim() == "Contribute"
    end

    assert doc(conn, "/howto/proposing-terms")
           |> LazyHTML.query("main a[href='/propose']")
           |> Enum.count() >= 1
  end

  @tag isc: 182
  test "ISC-182 no page calls the site read-only or says who decides use; the footer carries the site's line",
       %{conn: conn} do
    for path <- @pages do
      html = conn |> get(path) |> html_response(200)
      refute html =~ ~r/read-only/i, path
      f = doc(conn, path) |> LazyHTML.query("footer") |> LazyHTML.text()

      assert String.trim(f) =~
               ~r/\AThe terminology of trust and identity for humans and agentic AI/,
             path

      refute html =~ ~r/(WG0|the FG) decides which/, path
    end
  end
end
