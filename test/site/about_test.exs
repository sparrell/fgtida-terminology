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
    assert text(d, "#name-fits") =~ "keep running"
    outside = text(d, "main") |> String.replace(h, "") |> String.replace("(OTP)", "")
    refute outside =~ ~r/\bOTP\b/, "bare OTP outside the history paragraph"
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
    refute w =~ "ITU runs"
    assert "/about/cits" in hrefs(d, "#wider a")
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

  @tag isc: 107
  test "ISC-107 the CITS page gives sourced facts, quotes the ToR and links back", %{conn: conn} do
    d = doc(conn, ~p"/about/cits")
    t = text(d, "main")
    assert t =~ "Collaboration on Intelligent Transport Systems Communication Standards"
    assert t =~ "Global ITS Communication Standards Database"
    assert t =~ "CAISS"

    assert text(d, "#tor-quote") =~
             "The Focus Group will explore transforming into a Collaboration platform on Trust Management (e.g. similar to CITS)."

    links = hrefs(d, "main a")

    for u <- [
          "https://www.itu.int/en/ITU-T/extcoop/cits/Pages/default.aspx",
          "https://www.itu.int/en/ITU-T/extcoop/cits/Documents/ToR/CITS-ToR-2018-03-09.docx",
          "https://www.itu.int/itu-t/landscape?topic=tx21&group=g&search_text=",
          "https://www.itu.int/en/ITU-T/focusgroups/tida/Pages/ToR.aspx"
        ],
        do: assert(u in links, u)
  end

  @tag isc: 108
  test "ISC-108 about links each how-to page by name", %{conn: conn} do
    links = doc(conn, ~p"/about") |> hrefs("#how-it-works a")
    for p <- FgtidaTerminologyWeb.HowtoHTML.pages(), do: assert("/howto/#{p.slug}" in links)
  end

  @tag isc: 110
  test "ISC-110 about has a supply chain section naming the SBOM, AIBOM and the AI used",
       %{conn: conn} do
    d = doc(conn, ~p"/about")
    sc = text(d, "#supply-chain")

    for w <- [
          "SBOM",
          "AIBOM",
          "LifeOS",
          "Claude Code",
          "Opus",
          "Sonnet",
          "Haiku",
          "Duncan Sparrell",
          "CycloneDX",
          "identity"
        ],
        do: assert(sc =~ w, "missing #{w}")

    assert sc =~ "Neither is published yet"
    refute sc =~ "reviews and approves every change", "unsupported process claim"

    refute Enum.any?(hrefs(d, "#supply-chain a"), &(&1 =~ ~r/bom/i)),
           "links a BOM that does not exist"
  end
end
