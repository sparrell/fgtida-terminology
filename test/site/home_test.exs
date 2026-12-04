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

    for p <- ~w(/search /bibliography /howto /about /howto/versioning),
        do: assert(p in links, "missing #{p}")

    t = text(d, "main")
    assert t =~ "not on the site yet"
    assert t =~ "TR" and t =~ "TS"
    refute Enum.any?(links, &(&1 =~ ~r/\b(tr|ts)\b/i)), "links a TR or TS that is not served"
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
end
