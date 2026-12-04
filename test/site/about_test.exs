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
  test "ISC-104 about links CITS and names CAITS as a proposed work item", %{conn: conn} do
    d = doc(conn, ~p"/about")
    assert "https://www.itu.int/en/ITU-T/extcoop/cits/Pages/default.aspx" in hrefs(d, "#wider a")
    w = text(d, "#wider")
    assert w =~ "Collaboration on AI Trust Standards"
    assert w =~ "CAITS"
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
      assert LazyHTML.query(d, "header a[href='/about']") |> Enum.count() == 0
      classes = LazyHTML.query(d, "footer a") |> LazyHTML.attribute("class") |> Enum.uniq()
      assert length(classes) == 1, "footer links styled differently on #{path}"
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
    assert t =~ "CAITS"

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
          "identity"
        ],
        do: assert(sc =~ w, "missing #{w}")

    refute sc =~ "reviews and approves every change", "unsupported process claim"
  end

  @bom ~w(sbom.cdx.json sbom.spdx.json aibom.cdx.json aibom.spdx.json)
  defp bom(file), do: Path.join("priv/static/bom", file) |> File.read!() |> Jason.decode!()

  @tag isc: 111
  test "ISC-111 the supply-chain how-to explains both lists, both formats and how to check",
       %{conn: conn} do
    d = doc(conn, ~p"/howto/supply-chain")
    t = text(d, "main")

    for w <- ["SBOM", "AIBOM", "CycloneDX 1.6", "SPDX 2.3", "SPDX 3.0.1", "mix bom", "mix.lock"],
        do: assert(t =~ w, "missing #{w}")

    assert text(d, "#how-to-check") != ""
    assert "/howto/supply-chain" in hrefs(doc(conn, ~p"/howto"), "main a")
  end

  @tag isc: 112
  test "ISC-112 the four BOM files exist and are served as JSON", %{conn: conn} do
    for f <- @bom do
      c = get(conn, "/bom/#{f}")
      assert c.status == 200, f
      assert [ct | _] = get_resp_header(c, "content-type")
      assert ct =~ "json", f
      assert is_map(Jason.decode!(c.resp_body))
    end
  end

  @tag isc: 113
  test "ISC-113 both SBOMs list every production package in mix.lock at its locked version" do
    {lock, _} = Code.eval_file("mix.lock")

    # Production packages: top-level deps not limited to dev/test, plus everything
    # they need (non-optional), walked through mix.lock. No Mix.Dep calls, which
    # change the working directory under other async tests.
    top =
      for d <- Mix.Project.config()[:deps],
          opts = if(is_list(elem(d, tuple_size(d) - 1)), do: elem(d, tuple_size(d) - 1), else: []),
          only = List.wrap(opts[:only]),
          only == [] or :prod in only,
          do: elem(d, 0)

    needs = fn app ->
      case lock[app] do
        {:hex, _, _, _, _, ds, _, _} -> for {n, _, o} <- ds, !o[:optional], do: n
        _ -> []
      end
    end

    prod =
      Stream.iterate({top, MapSet.new()}, fn {[h | t], seen} ->
        if h in seen, do: {t, seen}, else: {needs.(h) ++ t, MapSet.put(seen, h)}
      end)
      |> Enum.find(fn {todo, _} -> todo == [] end)
      |> elem(1)

    want =
      for {name, {:hex, pkg, version, _, _, _, _, _}} <- lock,
          name in prod,
          into: %{},
          do: {to_string(pkg), version}

    assert map_size(want) > 10
    hex? = &String.starts_with?(&1 || "", "pkg:hex/")

    cdx =
      for c <- bom("sbom.cdx.json")["components"],
          hex?.(c["purl"]),
          into: %{},
          do: {c["name"], c["version"]}

    spdx =
      for p <- bom("sbom.spdx.json")["packages"],
          Enum.any?(p["externalRefs"] || [], &hex?.(&1["referenceLocator"])),
          into: %{},
          do: {p["name"], p["versionInfo"]}

    for {pkg, v} <- want do
      assert cdx[pkg] == v, "CycloneDX SBOM: #{pkg} #{inspect(cdx[pkg])} != lock #{v}"
      assert spdx[pkg] == v, "SPDX SBOM: #{pkg} #{inspect(spdx[pkg])} != lock #{v}"
    end
  end

  @tag isc: 115
  test "ISC-115 both AIBOMs name the harness, the tool and the three models with their roles" do
    cdx = bom("aibom.cdx.json")["components"]
    spdx = bom("aibom.spdx.json")["@graph"]

    for v <- ~w(8.761.0 2.1.336 claude-opus-5-5 claude-sonnet-5-5 claude-haiku-5-5) do
      c = Enum.find(cdx, &(&1["version"] == v))
      assert c && c["description"] != "", "CycloneDX AIBOM missing #{v}"
      p = Enum.find(spdx, &(&1["software_packageVersion"] == v))
      assert p && p["description"] != "", "SPDX AIBOM missing #{v}"
    end

    models = Enum.filter(cdx, &(&1["type"] == "machine-learning-model"))
    assert length(models) == 3
    assert Enum.all?(models, &(&1["supplier"]["name"] == "Anthropic"))
    assert Enum.count(spdx, &(&1["type"] == "ai_AIPackage")) == 3
  end

  @tag isc: 116
  test "ISC-116 about links the four files and the how-to, and says they are published",
       %{conn: conn} do
    d = doc(conn, ~p"/about")
    links = hrefs(d, "#supply-chain a")
    for f <- @bom, do: assert("/bom/#{f}" in links, "missing #{f}")
    assert "/howto/supply-chain" in links
    sc = text(d, "#supply-chain")
    refute sc =~ "not published", "still says unpublished"
    for w <- ["CycloneDX", "SPDX"], do: assert(sc =~ w)
  end

  @tag isc: 117
  test "ISC-117 no BOM link outside about and the supply-chain how-to", %{conn: conn} do
    for path <- ["/", "/bibliography", "/howto", "/howto/versioning", "/about/cits"] do
      d = doc(conn, path)
      refute Enum.any?(hrefs(d, "a"), &(&1 =~ ~r{^/bom/})), "BOM link on #{path}"
    end

    refute Enum.any?(hrefs(doc(conn, ~p"/about"), "footer a"), &(&1 =~ ~r{^/bom/}))
  end

  @tag isc: 118
  test "ISC-118 CAISS appears on no page", %{conn: conn} do
    pages =
      ["/", "/about", "/about/cits", "/howto"] ++
        Enum.map(FgtidaTerminologyWeb.HowtoHTML.pages(), &"/howto/#{&1.slug}")

    for p <- pages, do: refute(html(conn, p) =~ ~r/caiss/i, "CAISS on #{p}")
  end

  @tag isc: 120
  test "ISC-120 the SPDX AIBOM claims no AI profile and marks models as models" do
    g = bom("aibom.spdx.json")["@graph"]
    doc = Enum.find(g, &(&1["type"] == "SpdxDocument"))
    assert doc["profileConformance"] == ["core", "software"]

    for m <- Enum.filter(g, &(&1["type"] == "ai_AIPackage")),
        do: assert(m["software_primaryPurpose"] == "model", m["name"])
  end

  @tag isc: 121
  test "ISC-121 the supply-chain how-to claims only what the files hold", %{conn: conn} do
    t = text(doc(conn, ~p"/howto/supply-chain"), "main")

    refute t =~
             "every software package the running site uses, with its version, where it comes from, its checksum and its declared license"

    refute t =~ "each package and version should match"

    for w <- ["where the package publishes them", "build time", "Hex package", "AI profile"],
        do: assert(t =~ w, "missing #{w}")
  end

  @tag isc: 127
  test "ISC-127 no dev/test-only Hex package in either SBOM; build wrappers excluded" do
    {lock, _} = Code.eval_file("mix.lock")
    hex = for {_, {:hex, pkg, _, _, _, _, _, _}} <- lock, do: to_string(pkg)

    for name <- ~w(cc_precompiler elixir_make fine lazy_html sobelow sbom),
        name in hex do
      refute Enum.any?(bom("sbom.cdx.json")["components"], &(&1["name"] == name)), name
      refute Enum.any?(bom("sbom.spdx.json")["packages"], &(&1["name"] == name)), name
    end

    for name <- ~w(esbuild tailwind) do
      c = Enum.find(bom("sbom.cdx.json")["components"], &(&1["name"] == name))
      assert c["scope"] == "excluded", name
    end
  end

  @tag isc: 128
  test "ISC-128 both SBOMs list the vendored topbar from its own header" do
    c = Enum.find(bom("sbom.cdx.json")["components"], &(&1["name"] == "topbar"))
    assert c["version"] == "3.0.0"
    assert [%{"license" => %{"id" => "MIT"}}] = c["licenses"]
    p = Enum.find(bom("sbom.spdx.json")["packages"], &(&1["name"] == "topbar"))
    assert p["versionInfo"] == "3.0.0" and p["licenseDeclared"] == "MIT"
  end

  @tag isc: 130
  test "ISC-130 every BOM names the site at the mix.exs version" do
    v = Mix.Project.config()[:version]
    assert bom("sbom.cdx.json")["metadata"]["component"]["version"] == v
    assert bom("aibom.cdx.json")["metadata"]["component"]["version"] == v
    assert bom("sbom.spdx.json")["name"] =~ "-" <> v
    assert Jason.encode!(bom("aibom.spdx.json")) =~ "aibom-" <> v
    refute Jason.encode!(bom("aibom.spdx.json")) =~ ~r/aibom-(?!#{Regex.escape(v)})\d+\.\d+\.\d+/
  end

  @tag isc: 131
  test "ISC-131 SPDX marks the build-only wrappers as build dependencies" do
    doc = bom("sbom.spdx.json")

    ids =
      for p <- doc["packages"],
          p["name"] in ~w(esbuild tailwind),
          into: %{},
          do: {p["SPDXID"], p["name"]}

    # the two Hex wrappers and the esbuild binary
    assert map_size(ids) == 3
    rels = doc["relationships"]

    for {id, _} <- ids do
      refute Enum.any?(
               rels,
               &(&1["relationshipType"] == "DEPENDS_ON" and &1["relatedSpdxElement"] == id)
             )

      assert Enum.any?(
               rels,
               &(&1["relationshipType"] == "BUILD_DEPENDENCY_OF" and &1["spdxElementId"] == id)
             )
    end
  end

  @tag isc: 132
  test "ISC-132 About and the home page do not overstate", %{conn: conn} do
    refute text(doc(conn, ~p"/about"), "main") =~ "every software package"
    refute text(doc(conn, ~p"/"), "main") =~ "for each feature"
  end

  @tag isc: 133
  test "ISC-133 both SBOMs list the asset build tools at the configured versions" do
    tw = Application.get_env(:tailwind, :version)
    es = Application.get_env(:esbuild, :version)
    cs = bom("sbom.cdx.json")["components"]
    t = Enum.find(cs, &(&1["name"] == "tailwindcss"))
    e = Enum.find(cs, &(&1["name"] == "esbuild" and &1["version"] == es))
    assert t["version"] == tw and t["scope"] == "required"
    assert e["scope"] == "excluded"

    doc = bom("sbom.spdx.json")
    assert Enum.any?(doc["packages"], &(&1["name"] == "tailwindcss" and &1["versionInfo"] == tw))
    ep = Enum.find(doc["packages"], &(&1["name"] == "esbuild" and &1["versionInfo"] == es))

    assert Enum.any?(
             doc["relationships"],
             &(&1["relationshipType"] == "BUILD_DEPENDENCY_OF" and
                 &1["spdxElementId"] == ep["SPDXID"])
           )
  end

  @tag isc: 134
  test "ISC-134 mix bom runs the dependency audits; About says when", %{conn: conn} do
    src = File.read!("lib/mix/tasks/bom.ex")
    assert src =~ ~s("deps.audit") and src =~ ~s("hex.audit")
    assert text(doc(conn, ~p"/about"), "main") =~ "whenever its bill of materials is built"
  end
end
