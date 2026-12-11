defmodule FgtidaTerminologyWeb.HomeTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  defp doc(conn, path), do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()
  defp text(d, sel), do: LazyHTML.query(d, sel) |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
  defp hrefs(d, sel), do: LazyHTML.query(d, sel) |> LazyHTML.attribute("href")

  @logo "priv/static/images/fg-tida-logo.png"

  @tag isc: 122
  test "ISC-122 the home page shows the logo and links every feature", %{conn: conn} do
    d = doc(conn, ~p"/")
    assert LazyHTML.query(d, ~s(main img[alt="FG-TIDA logo"])) |> Enum.count() == 1
    links = hrefs(d, "main a")

    cards = hrefs(d, "#features a")
    assert cards == ~w(/search /bibliography /howto /propose /caits)
    assert text(d, "#features") =~ "Contribute"
    refute text(d, "#features") =~ "term[src]"

    lower = hrefs(d, "footer a")
    assert "/about" in lower and "/howto/versioning" in lower
    refute "/about" in cards or "/howto/versioning" in cards

    t = text(d, "main")
    refute t =~ "not on the site yet"
    assert t =~ "Technical Report" and t =~ "Technical Specification" and t =~ "generated"
    assert "/howto/tr-and-ts" in links

    refute Enum.any?(links, &(&1 =~ ~r/\.(docx|pdf|rst)$/)),
           "links a TR or TS file that is not served"
  end

  @tag isc: 123
  test "ISC-123 search lives at /search and old /?q= links redirect there", %{conn: conn} do
    assert conn |> get(~p"/search") |> html_response(200) =~ "search-form"
    c = get(conn, "/?q=trust&source=b-X")
    assert redirected_to(c, 302) == "/search?q=trust&source=b-X"
  end

  @tag isc: 124
  test "ISC-124 the header shows the logo, the title links home, Search goes to /search",
       %{conn: conn} do
    for path <- ["/", "/about", "/search"] do
      d = doc(conn, path)

      assert LazyHTML.query(d, ~s(header img[src="/images/fg-tida-logo.png"])) |> Enum.count() ==
               1,
             "no header logo on #{path}"

      assert "/search" in hrefs(d, "header a"), path
      assert "/" in hrefs(d, "header a"), path
    end

    assert "/images/fg-tida-logo.png" in hrefs(doc(conn, "/"), ~s(link[rel="icon"]))
  end

  @tag isc: 126
  test "ISC-126 the logo is the datatracker's file, byte for byte" do
    sha = :crypto.hash(:sha256, File.read!(@logo)) |> Base.encode16(case: :lower)
    assert sha == "39ef3ba3e219d70854bee6164e58d1afa1a02fb73ce6b0f93ae7d24201ab670f"
  end

  @hero_line "The terminology of trust and identity for humans and agentic AI"

  @tag isc: 205
  test "ISC-205 the home page opens with a hero: eyebrow, h1, lede, two buttons", %{conn: conn} do
    d = doc(conn, ~p"/")
    assert text(d, "#hero .tida-eyebrow") =~ "FG-TIDA"
    assert text(d, "#hero h1") =~ @hero_line
    assert LazyHTML.query(d, "h1") |> Enum.count() == 1
    assert text(d, "#hero") =~ "each with its source"
    assert hrefs(d, "#hero a.tida-btn") == ~w(/search /propose)
  end

  @tag isc: 322
  test "ISC-322 the eyebrow names the Focus Group, WG0 UCTO and links to tida.community", %{
    conn: conn
  } do
    d = doc(conn, ~p"/")

    assert String.trim(text(d, "#hero p.tida-eyebrow")) ==
             "Focus Group on Trust and Identity for Humans and Agentic AI (FG-TIDA) WG0 UCTO Terminology"

    assert hrefs(d, "#hero p.tida-eyebrow a") == ["https://tida.community/"]

    assert String.trim(text(d, "#hero p.tida-eyebrow a")) ==
             "Focus Group on Trust and Identity for Humans and Agentic AI (FG-TIDA)"
  end

  @tag isc: 206
  test "ISC-206 the colours are the FG-TIDA website's and the hero runs blue to yellow" do
    css = File.read!("assets/css/app.css") |> String.downcase()
    for c <- ~w(#0f5082 #f7cb15 #009cd5), do: assert(css =~ c, "missing #{c}")
    [hero] = Regex.run(~r/\.tida-hero\s*\{[^}]*\}/, css)
    assert hero =~ "linear-gradient"
  end

  @tag isc: 207
  test "ISC-207 a statement band links FG-TIDA's own website", %{conn: conn} do
    d = doc(conn, ~p"/")
    assert text(d, "#why") =~ "common words"
    assert hrefs(d, "#why a") == ["https://tida.community"]
    assert text(d, "#why") =~ "FG-TIDA's own website"
  end

  @tag isc: 208
  test "ISC-208 the home page claims no official status and copies no news", %{conn: conn} do
    t = doc(conn, ~p"/") |> text("main") |> String.downcase()

    for phrase <- [
          "official website",
          "press release",
          "supporters",
          "join the focus group",
          "convened by itu",
          "under the auspices"
        ] do
      refute t =~ phrase, "home page says: #{phrase}"
    end
  end

  @tag isc: 222
  test "ISC-222 the home page says who runs the site", %{conn: conn} do
    d = conn |> get(~p"/") |> html_response(200) |> LazyHTML.from_document()
    t = d |> LazyHTML.query("#who-runs") |> LazyHTML.text() |> String.replace(~r/\s+/, " ")
    assert t =~ "working prototype, run by a WG0 participant"
    refute t =~ "official"
  end

  @tag isc: 223
  test "ISC-223 the README says the site is public as a preview" do
    status =
      File.read!("README.md")
      |> String.split("\n")
      |> Enum.find(&String.starts_with?(&1, "**Status:**"))

    assert status =~ "public as a preview at <https://terms.sfractal.com>"
    refute File.read!("README.md") =~ "not public yet"
  end

  @tag isc: 211
  test "ISC-211 the README opens with the hero line" do
    assert File.read!("README.md") |> String.split("\n## ") |> hd() =~ @hero_line
  end
end
