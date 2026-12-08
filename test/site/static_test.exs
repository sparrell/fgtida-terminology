defmodule FgtidaTerminologyWeb.StaticTest do
  # Not async: ISC-271 puts a fingerprinted copy of theme.js beside the real one for the
  # length of the test, the way `mix phx.digest` does in the production image.
  use FgtidaTerminologyWeb.ConnCase, async: false

  @hash "0123456789abcdef0123456789abcdef"

  @tag isc: 271
  test "ISC-271 a listed top-level static file is served under its fingerprinted name",
       %{conn: conn} do
    assert "theme.js" in FgtidaTerminologyWeb.static_paths()

    dir = Application.app_dir(:fgtida_terminology, "priv/static")
    copy = Path.join(dir, "theme-#{@hash}.js")
    File.cp!(Path.join(dir, "theme.js"), copy)
    on_exit(fn -> File.rm(copy) end)

    plain = get(conn, "/theme.js")
    assert plain.status == 200

    served = get(conn, "/theme-#{@hash}.js")
    assert served.status == 200
    assert [type] = get_resp_header(served, "content-type")
    assert type =~ "javascript"
    assert served.resp_body == plain.resp_body
  end

  @tag isc: 271
  test "ISC-271 every listed top-level file has its fingerprint prefix allowed" do
    files = Enum.filter(FgtidaTerminologyWeb.static_paths(), &String.contains?(&1, "."))
    assert files != []

    for f <- files do
      assert (Path.rootname(f) <> "-") in FgtidaTerminologyWeb.static_fingerprint_prefixes(), f
    end
  end

  @tag isc: 272
  test "ISC-272 a top-level path that is not a listed file or its fingerprint is refused",
       %{conn: conn} do
    for path <- ["/mix-#{@hash}.exs", "/other-#{@hash}.js", "/themes.js", "/theme.js.map"] do
      assert get(conn, path).status == 404, path
    end
  end
end
