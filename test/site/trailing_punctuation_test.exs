defmodule FgtidaTerminologyWeb.TrailingPunctuationTest do
  # F21: a mail client that takes a sentence's full stop into a link must not strand the reader
  # (Siefollah, 2026-12-10: the invitation's "https://terms.sfractal.com/signin." gave a bare 404).
  use FgtidaTerminologyWeb.ConnCase, async: true

  @tag isc: 293
  test "ISC-293 trailing punctuation redirects to the same path without it", %{conn: conn} do
    for {path, to} <- [
          {"/signin.", "/signin"},
          {"/signin,", "/signin"},
          {"/signin).", "/signin"},
          {"/signin%22", "/signin"},
          {"/signin%3E", "/signin"},
          {"/terms/trust;", "/terms/trust"},
          {"/howto/access!", "/howto/access"}
        ] do
      c = get(build_conn(), path)
      assert c.status == 301, path
      assert get_resp_header(c, "location") == [to], path
    end

    c = get(conn, "/search.?q=trust")
    assert c.status == 301
    assert get_resp_header(c, "location") == ["/search?q=trust"]
  end

  @tag isc: 293
  test "ISC-293 the redirected sign-in link shows the sign-in form", %{conn: conn} do
    to = conn |> get("/signin.") |> redirected_to(301)
    page = get(build_conn(), to)
    assert html_response(page, 200) =~ ~s(name="signin[email]")
  end

  @tag isc: 294
  test "ISC-294 the redirect never leaves the site and never applies to a POST" do
    for path <- [
          "//evil.example.",
          "/%2F%2Fevil.example.",
          "/\\evil.example.",
          "/%5Cevil.example."
        ] do
      c = get(build_conn(), path)
      refute c.status == 301, path
    end

    # The guard itself, on the raw path a real request line carries (the test client reads a
    # leading `//` as a host): only a plain on-site path may be a redirect target.
    for path <- ["//evil.example.", "/\\evil.example.", "/%2F%2Fevil.example."] do
      c = %{build_conn() | request_path: path, method: "GET"}
      refute FgtidaTerminologyWeb.TrailingPunctuation.call(c, []).halted, path
    end

    # Dots that are only punctuation fall back to an on-site page, never off it.
    location = build_conn() |> get("/..") |> get_resp_header("location")
    assert location in [[], ["/"]]

    c = post(build_conn(), "/signin.", %{})
    refute c.status == 301
  end

  @tag isc: 295
  test "ISC-295 an unknown page is a 404 that links home and sign-in" do
    c = get(build_conn(), "/no-such-page")
    body = html_response(c, 404)
    assert body =~ "not found"
    assert body =~ ~s(href="/")
    assert body =~ ~s(href="/signin")
    refute String.trim(body) == "Not Found"
  end
end
