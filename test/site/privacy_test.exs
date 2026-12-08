defmodule FgtidaTerminologyWeb.PrivacyTest do
  # Not async: ISC-267 changes the :privacy_contact app setting.
  use FgtidaTerminologyWeb.ConnCase, async: false

  defp doc(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()
  defp text(d, sel), do: LazyHTML.query(d, sel) |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
  defp hrefs(d, sel), do: LazyHTML.query(d, sel) |> LazyHTML.attribute("href")

  @pages [
    "/",
    "/search",
    "/bibliography",
    "/terms/trust",
    "/howto",
    "/about",
    "/signin",
    "/privacy"
  ]

  @tag isc: 260
  test "ISC-260 the privacy note says who runs the site and that it changes at handover",
       %{conn: conn} do
    d = doc(conn, ~p"/privacy")
    assert text(d, "h1") == "Privacy note"
    who = text(d, "#who")
    assert who =~ "Duncan Sparrell"
    assert who =~ "sFractal Consulting"
    assert who =~ "working prototype"
    assert who =~ "FG-TIDA WG0"
    assert who =~ "This note will be updated when FG-TIDA takes the site over"
  end

  @tag isc: 261
  test "ISC-261 the privacy note says what a reader meets without signing in", %{conn: conn} do
    t = doc(conn, ~p"/privacy") |> text("#reading")
    assert t =~ "no sign-in"
    assert t =~ "cookie"
    assert t =~ "12 hours"
    assert t =~ "IP address"
    assert t =~ "short time"
    assert t =~ "theme"
    assert t =~ "no analytics"
    assert t =~ "nothing is loaded from another site"
  end

  @tag isc: 262
  test "ISC-262 the privacy note says what is held about an editor and what signing in does",
       %{conn: conn} do
    t = doc(conn, ~p"/privacy") |> text("#signing-in")
    for w <- ["name", "email address", "organization", "role", "by hand"], do: assert(t =~ w)
    assert t =~ "mail provider"
    assert t =~ "encrypted"
    assert t =~ "logged"
  end

  @tag isc: 263
  test "ISC-263 the privacy note says what is public and that the email address is not",
       %{conn: conn} do
    t = doc(conn, ~p"/privacy") |> text("#public")
    assert t =~ "name and organization"
    assert t =~ "pull request"
    assert t =~ "git history"
    assert t =~ "never displayed"
    assert t =~ "not in the repository"
  end

  @tag isc: 264
  test "ISC-264 the privacy note says what cannot be undone", %{conn: conn} do
    t = doc(conn, ~p"/privacy") |> text("#cannot-undo")
    assert t =~ "correct or anonymise"
    assert t =~ "on request"
    assert t =~ "cannot be fully erased"
  end

  @tag isc: 265
  test "ISC-265 the privacy note names the outside services", %{conn: conn} do
    t = doc(conn, ~p"/privacy") |> text("#services")
    assert t =~ "Fly.io"
    assert t =~ "United States"
    assert t =~ "Postmark"
    assert t =~ "GitHub"
  end

  @tag isc: 266
  test "ISC-266 the privacy note claims no GitHub account and no names in the reports",
       %{conn: conn} do
    d = doc(conn, ~p"/privacy")
    held = text(d, "#signing-in")
    refute held =~ "GitHub", "the list of what is held must not name a GitHub account"
    assert text(d, "#public") =~ "does not ask for or record a GitHub account"
    refute text(d, "main") =~ ~r/generated reports?/i
  end

  @tag isc: 267
  test "ISC-267 the contact line shows PRIVACY_CONTACT when set, the maintainer otherwise",
       %{conn: conn} do
    before = Application.get_env(:fgtida_terminology, :privacy_contact)
    on_exit(fn -> Application.put_env(:fgtida_terminology, :privacy_contact, before) end)

    Application.put_env(:fgtida_terminology, :privacy_contact, nil)
    d = doc(conn, ~p"/privacy")
    assert text(d, "#contact") =~ "@sparrell"
    assert hrefs(d, "#contact a") == ["https://github.com/sparrell"]

    address = "privacy" <> "@" <> "example.org"
    Application.put_env(:fgtida_terminology, :privacy_contact, address)
    d = doc(conn, ~p"/privacy")
    assert text(d, "#contact") =~ address
    assert hrefs(d, "#contact a") == ["mailto:" <> address]
  end

  @tag isc: 268
  test "ISC-268 every footer links the privacy note, and so does the sign-in page",
       %{conn: conn} do
    for path <- @pages do
      a = doc(conn, path) |> LazyHTML.query("footer a[href='/privacy']")
      assert Enum.count(a) == 1, path
      assert a |> LazyHTML.text() |> String.trim() == "Privacy", path
    end

    link = doc(conn, ~p"/signin") |> LazyHTML.query("#signin a[href='/privacy']")
    assert link |> LazyHTML.text() |> String.trim() == "privacy note"
  end
end
