defmodule FgtidaTerminologyWeb.HowtoTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  defp doc(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()

  @tag isc: 92
  test "ISC-92 /howto lists every page and states the how-to-first rule", %{conn: conn} do
    d = doc(conn, ~p"/howto")
    text = LazyHTML.text(d)
    assert text =~ ~r/written\s+before\s+the feature is built/
    assert text =~ "part of that feature's requirements"

    for p <- FgtidaTerminologyWeb.HowtoHTML.pages() do
      assert LazyHTML.query(d, "#howto-#{p.slug} a") |> LazyHTML.attribute("href") == [
               "/howto/#{p.slug}"
             ]

      conn |> get("/howto/#{p.slug}") |> html_response(200)
    end
  end

  @tag isc: 93
  test "ISC-93 the header links to /howto on every page", %{conn: conn} do
    for path <- ["/", "/bibliography", "/terms/trust", "/howto", "/howto/versioning"] do
      hrefs = doc(conn, path) |> LazyHTML.query("header nav a") |> LazyHTML.attribute("href")
      assert "/howto" in hrefs, "no How-to link on #{path}"
    end
  end

  @tag isc: 94
  test "ISC-94 the versioning page states the SemVer rules and links semver.org", %{conn: conn} do
    d = doc(conn, ~p"/howto/versioning")
    assert "https://semver.org/" in (LazyHTML.query(d, "a") |> LazyHTML.attribute("href"))
    assert LazyHTML.query(d, "#semver-a") |> LazyHTML.text() =~ "incompatible"
    assert LazyHTML.query(d, "#semver-a") |> LazyHTML.text() =~ "0"
    assert LazyHTML.query(d, "#semver-b") |> LazyHTML.text() =~ "new terms or new features"
    assert LazyHTML.query(d, "#semver-c") |> LazyHTML.text() =~ "bug fixes"
  end

  @tag isc: 95
  test "ISC-95 every page's footer shows the mix.exs version linked to the versioning page",
       %{conn: conn} do
    vsn = Mix.Project.config()[:version]

    for path <- ["/", "/bibliography", "/terms/trust", "/howto"] do
      v = doc(conn, path) |> LazyHTML.query("footer #site-version")
      assert LazyHTML.text(v) == "v" <> vsn, "wrong version on #{path}"
      assert LazyHTML.attribute(v, "href") == ["/howto/versioning"]
    end
  end

  @tag isc: 97
  test "ISC-97 the proposing page is labelled proposed and lists the four states", %{conn: conn} do
    d = doc(conn, ~p"/howto/proposing-terms")
    assert LazyHTML.query(d, "#proposed-banner") |> LazyHTML.text() =~ "WG0 has not agreed"

    states = LazyHTML.query(d, "#states li strong") |> Enum.map(&LazyHTML.text/1)
    assert states == ["contributed", "maintainer-approved", "wg0", "fg"]
    assert LazyHTML.text(d) =~ "Merging a pull request makes"
    assert "/howto/access" in (LazyHTML.query(d, "main a") |> LazyHTML.attribute("href"))
  end

  @tag isc: 98
  test "ISC-98 an unknown or path-like how-to slug is a 404", %{conn: conn} do
    for slug <- ["nope", "..%2Fmix.exs", "index"] do
      assert conn |> get("/howto/#{slug}") |> html_response(404)
    end
  end

  @tag isc: 99
  test "ISC-99 the access page is proposed and names who may read, propose and approve",
       %{conn: conn} do
    d = doc(conn, ~p"/howto/access")
    assert LazyHTML.query(d, "#proposed-banner") |> LazyHTML.text() =~ "WG0 has not agreed"
    t = LazyHTML.query(d, "#access-rules") |> LazyHTML.text()
    assert t =~ "everyone"
    assert t =~ "editor list"
    assert t =~ "maintainer"
    assert t =~ "WG0 meeting"
    refute LazyHTML.text(d) =~ "not decided"
  end

  @tag isc: 100
  test "ISC-100 the header shows a short title below sm and the full one from sm up",
       %{conn: conn} do
    for path <- ["/", "/bibliography", "/howto"] do
      d = doc(conn, path)
      short = LazyHTML.query(d, "header #title-short")
      full = LazyHTML.query(d, "header #title-full")
      assert LazyHTML.text(short) == "FG-TIDA"
      assert LazyHTML.attribute(short, "class") |> hd() =~ "sm:hidden"
      assert LazyHTML.text(full) == "FG-TIDA Terminology"
      assert LazyHTML.attribute(full, "class") |> hd() =~ "hidden sm:inline"
    end
  end

  @tag isc: 156
  test "ISC-156 the access page states the sign-in method and the stages of the list", %{
    conn: conn
  } do
    d = doc(conn, ~p"/howto/access")
    assert LazyHTML.query(d, "#proposed-banner") |> LazyHTML.text() =~ "WG0 has not agreed"
    t = d |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
    assert t =~ "6-digit code"
    assert t =~ "10 minutes"
    assert t =~ "kept by hand"
    assert t =~ "not stored in the site's public repository"
    stages = LazyHTML.query(d, "#list-stages") |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
    assert stages =~ "only the site's maintainer"
    assert stages =~ "FG-TIDA management"
    assert stages =~ "everyone"
    assert "/signin" in (LazyHTML.query(d, "a") |> LazyHTML.attribute("href"))
    refute t =~ "@"
  end
end
