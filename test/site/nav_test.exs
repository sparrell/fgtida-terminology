defmodule FgtidaTerminologyWeb.NavTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  defp doc(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()

  @pages ["/", "/search", "/bibliography", "/terms/trust", "/howto", "/about", "/signin"]

  @tag isc: 181
  test "ISC-181 every header links Contribute term[src]:definition to /propose", %{conn: conn} do
    for path <- @pages do
      d = doc(conn, path)
      a = LazyHTML.query(d, "header nav a[href='/propose']")
      assert Enum.count(a) == 1, path
      t = LazyHTML.text(a)
      assert t =~ "Contribute term[src]:definition" and t =~ "Contribute", path
      nav = LazyHTML.query(d, "header nav a") |> LazyHTML.attribute("href")
      assert nav == ~w(/search /bibliography /howto /propose), path
    end

    assert conn |> get(~p"/howto/proposing-terms") |> html_response(200) =~
             "Contribute term[src]:definition"
  end

  @tag isc: 182
  test "ISC-182 no page calls the site read-only; the footer says WG0 decides", %{conn: conn} do
    for path <- @pages do
      html = conn |> get(path) |> html_response(200)
      refute html =~ ~r/read-only/i, path
      f = doc(conn, path) |> LazyHTML.query("footer") |> LazyHTML.text()
      assert f =~ "WG0 decides", path
      refute f =~ "the FG decides", path
    end
  end
end
