defmodule FgtidaTerminologyWeb.AboutTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  defp html(conn, path), do: conn |> get(path) |> html_response(200)
  defp doc(conn, path), do: html(conn, path) |> LazyHTML.from_document()
  defp text(d, sel), do: LazyHTML.query(d, sel) |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
  defp hrefs(d, sel), do: LazyHTML.query(d, sel) |> LazyHTML.attribute("href")

  @tag isc: 101
  test "ISC-101 about explains how the site works and links to the how-to section",
       %{conn: conn} do
    d = doc(conn, ~p"/about")
    assert text(d, "h1") == "About this site"
    assert text(d, "#how-it-works") =~ "git"
    assert "/howto" in hrefs(d, "#how-it-works a")
  end

  @tag isc: 102
  test "ISC-102 about names the stack and tells the One Tough Platform story", %{conn: conn} do
    d = doc(conn, ~p"/about")
    stack = text(d, "#built-on")
    for w <- ["Erlang", "Elixir", "OTP", "Phoenix"], do: assert(stack =~ w)
    h = text(d, "#otp-history")
    assert h =~ "Open Telecom Platform"
    assert h =~ "One Tough Platform"
    assert h =~ "Duncan Sparrell"
    assert LazyHTML.query(d, "#otp-history .ref-todo") |> Enum.count() == 1
  end

  @tag isc: 103
  test "ISC-103 about says why the stack, including security, and that an AI can make changes",
       %{conn: conn} do
    d = doc(conn, ~p"/about")
    assert text(d, "#why") =~ "secur"
    ai = text(d, "#no-elixir-needed")
    assert ai =~ "AI"
    for w <- ["Elixir", "Phoenix"], do: assert(ai =~ w)
  end

  @tag isc: 104
  test "ISC-104 about links CITS and names CAISS as a proposed work item", %{conn: conn} do
    d = doc(conn, ~p"/about")
    assert "https://www.itu.int/en/ITU-T/extcoop/cits/Pages/default.aspx" in hrefs(d, "#wider a")
    w = text(d, "#wider")
    assert w =~ "Collaboration on AI Systems Standards"
    assert w =~ "CAISS"
    assert w =~ "Dispatch Committee"
    assert w =~ "proposed"
  end

  @tag isc: 105
  test "ISC-105 every footer links to about, and the header does from sm up", %{conn: conn} do
    for path <- ["/", "/bibliography", "/terms/trust", "/howto", "/about"] do
      d = doc(conn, path)
      assert "/about" in hrefs(d, "footer a"), "no footer About on #{path}"
      a = LazyHTML.query(d, "header nav a[href='/about']")
      assert Enum.count(a) == 1
      assert LazyHTML.attribute(a, "class") |> hd() =~ "hidden sm:inline-flex"
    end
  end

  @tag isc: 106
  test "ISC-106 Open Telecom Platform appears only in the OTP history paragraph", %{conn: conn} do
    pages =
      ["/", "/bibliography", "/terms/trust", "/howto"] ++
        Enum.map(FgtidaTerminologyWeb.HowtoHTML.pages(), &"/howto/#{&1.slug}")

    for path <- pages, do: refute(html(conn, path) =~ "Open Telecom Platform", path)

    d = doc(conn, ~p"/about")

    outside =
      LazyHTML.text(d)
      |> String.replace(~r/\s+/, " ")
      |> String.replace(text(d, "#otp-history"), "")

    refute outside =~ "Open Telecom Platform"
  end
end
