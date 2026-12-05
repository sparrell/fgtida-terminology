defmodule Mix.Tasks.Bom do
  @shortdoc "Writes the site's SBOM and AIBOM, each in CycloneDX and SPDX"

  @moduledoc """
  Writes the four bill-of-materials files the About page links:

    * `priv/static/bom/sbom.cdx.json`   – software, CycloneDX 1.6 (from the `sbom` package)
    * `priv/static/bom/sbom.spdx.json`  – software, SPDX 2.3 (converted from the CycloneDX file)
    * `priv/static/bom/aibom.cdx.json`  – AI, CycloneDX 1.6
    * `priv/static/bom/aibom.spdx.json` – AI, SPDX 3.0.1 (AI package type; the full AI profile is not claimed)

  The SBOM covers what the production build uses: Hex packages reached from the
  top-level deps that are not limited to dev or test (walked through mix.lock,
  because the sbom tool lets test-only transitive packages through), Erlang and
  Elixir's own applications, and the vendored JavaScript in `assets/vendor`.
  Build-only wrappers and esbuild are marked with scope `excluded`; Tailwind CSS is
  listed as required because its CSS ships. `mix deps.audit` and `mix hex.audit` run
  first and any finding stops the task. All four files are checked
  against their schemas (`scripts/validate-boms.ts`); the task fails if any is invalid. Both AIBOM files come from
  `data/aibom.yaml`. See `/howto/supply-chain`.

      mix bom
  """
  use Mix.Task

  @out "priv/static/bom"
  @aibom_source "data/aibom.yaml"

  @impl true
  def run(_args) do
    audit!()
    File.mkdir_p!(@out)
    cdx_path = Path.join(@out, "sbom.cdx.json")

    cyclonedx!(cdx_path, 5)

    cdx =
      cdx_path
      |> File.read!()
      |> Jason.decode!()
      |> fix_license_ids()
      |> keep_prod_only(prod_hex_packages())
      |> mark_build_only(~w(esbuild tailwind))
      |> add_vendored(vendored_js())
      |> add_build_tools()

    write!("sbom.cdx.json", cdx)
    write!("sbom.spdx.json", spdx_sbom(cdx))

    ai = YamlElixir.read_from_file!(@aibom_source)
    version = Mix.Project.config()[:version]
    write!("aibom.cdx.json", cdx_aibom(ai, version))
    write!("aibom.spdx.json", spdx_aibom(ai, version))

    case System.cmd("bun", ["scripts/validate-boms.ts"], stderr_to_stdout: true) do
      {out, 0} ->
        Mix.shell().info(
          out
          |> String.split("\n")
          |> Enum.filter(&(&1 =~ ~r/^valid/))
          |> Enum.join("\n")
        )

      {out, _} ->
        Mix.raise("mix bom: a BOM file failed its schema check; do not publish it.\n" <> out)
    end
  end

  # Hex packages the production build uses: top-level deps not limited to dev or
  # test, plus everything they need (non-optional), walked through mix.lock.
  @doc false
  def prod_hex_packages do
    {lock, _} = Code.eval_file("mix.lock")

    top =
      for d <- Mix.Project.config()[:deps],
          opts = if(is_list(elem(d, tuple_size(d) - 1)), do: elem(d, tuple_size(d) - 1), else: []),
          only = List.wrap(opts[:only]),
          only == [] or :prod in only,
          do: elem(d, 0)

    walk(top, lock, MapSet.new())
    |> Enum.flat_map(fn app ->
      case lock[app] do
        {:hex, pkg, _, _, _, _, _, _} -> [to_string(pkg)]
        _ -> []
      end
    end)
    |> MapSet.new()
  end

  defp walk([], _lock, seen), do: seen

  defp walk([app | rest], lock, seen) do
    if app in seen do
      walk(rest, lock, seen)
    else
      needs =
        case lock[app] do
          {:hex, _, _, _, _, ds, _, _} -> for {n, _, o} <- ds, !o[:optional], do: n
          _ -> []
        end

      walk(needs ++ rest, lock, MapSet.put(seen, app))
    end
  end

  @doc false
  def keep_prod_only(cdx, prod) do
    drop =
      for c <- cdx["components"] || [],
          String.starts_with?(c["purl"] || "", "pkg:hex/"),
          c["name"] not in prod,
          into: MapSet.new(),
          do: c["bom-ref"]

    cdx
    |> Map.update!("components", fn cs -> Enum.reject(cs, &(&1["bom-ref"] in drop)) end)
    |> Map.update("dependencies", [], fn ds ->
      for d <- ds,
          d["ref"] not in drop,
          do: Map.update(d, "dependsOn", [], &Enum.reject(&1, fn r -> r in drop end))
    end)
  end

  @doc false
  def mark_build_only(cdx, names),
    do:
      Map.update!(cdx, "components", fn cs ->
        Enum.map(cs, &if(&1["name"] in names, do: Map.put(&1, "scope", "excluded"), else: &1))
      end)

  # Vendored JavaScript, named and versioned from each file's own license header
  # ("@license MIT" then "<name> <version>").
  @doc false
  def vendored_js do
    for path <- Path.wildcard("assets/vendor/*.js"),
        head = path |> File.read!() |> binary_part(0, 400),
        [_, lic] <- [Regex.run(~r/@license\s+(\S+)/, head)],
        [_, name, ver] <- [Regex.run(~r/\*\s+([a-z][\w.-]*)\s+v?(\d+\.\d+\.\d+)/, head)] do
      %{
        "bom-ref" => "vendor:#{name}@#{ver}",
        "type" => "library",
        "name" => name,
        "version" => ver,
        "scope" => "required",
        "licenses" => [%{"license" => %{"id" => lic}}],
        "purl" => "pkg:generic/#{name}@#{ver}",
        "description" => "Vendored JavaScript, #{path}"
      }
    end
  end

  @doc false
  def add_vendored(cdx, comps), do: Map.update!(cdx, "components", &(&1 ++ comps))

  # The tools the asset build runs, at the versions config/config.exs pins.
  # Tailwind CSS's generated CSS ships in every page, so it is required;
  # esbuild only bundles the JavaScript, so it is a build tool (excluded).
  @doc false
  def add_build_tools(cdx) do
    root = cdx["metadata"]["component"]["bom-ref"]

    tools =
      for {name, app, scope, url} <- [
            {"tailwindcss", :tailwind, "required", "https://github.com/tailwindlabs/tailwindcss"},
            {"esbuild", :esbuild, "excluded", "https://github.com/evanw/esbuild"}
          ],
          ver = Application.get_env(app, :version) do
        %{
          "bom-ref" => "tool:#{name}@#{ver}",
          "type" => "application",
          "name" => name,
          "version" => ver,
          "scope" => scope,
          "licenses" => [%{"license" => %{"id" => "MIT"}}],
          "purl" => "pkg:npm/#{name}@#{ver}",
          "externalReferences" => [%{"type" => "vcs", "url" => url}],
          "description" => "Asset build tool, version from config/config.exs"
        }
      end

    refs = Enum.map(tools, & &1["bom-ref"])

    cdx
    |> Map.update!("components", &(&1 ++ tools))
    |> Map.update("dependencies", [], fn ds ->
      Enum.map(
        ds,
        &if(&1["ref"] == root,
          do: Map.update(&1, "dependsOn", refs, fn d -> d ++ refs end),
          else: &1
        )
      )
    end)
  end

  # Known-vulnerability audits run every time the BOM is built; any finding
  # stops the build, so About's "audits its dependencies" stays true.
  # The sbom package fetches Hex metadata for every package with a fixed 5 s
  # timeout and exits on the first slow reply (seen twice on 2026-12-05), so the
  # step is retried; the output is the same on every successful run.
  defp cyclonedx!(cdx_path, attempts) do
    Mix.Task.rerun("sbom.cyclonedx", [
      "--force",
      "--pretty",
      "--only",
      "prod",
      "--no-vulnerabilities",
      "--format",
      "json",
      "--output",
      cdx_path
    ])
  catch
    :exit, reason when attempts > 1 ->
      Mix.shell().info(
        "sbom.cyclonedx timed out (#{inspect(reason) |> String.slice(0, 80)}); retrying"
      )

      cyclonedx!(cdx_path, attempts - 1)
  end

  defp audit! do
    for task <- ["deps.audit", "hex.audit"] do
      case System.cmd("mix", [task], stderr_to_stdout: true) do
        {out, 0} ->
          Mix.shell().info(
            "* #{task}: " <> (out |> String.trim() |> String.split("\n") |> List.last())
          )

        {out, _} ->
          Mix.raise("mix bom: #{task} found a problem; fix it before publishing.\n" <> out)
      end
    end
  end

  defp write!(name, map) do
    path = Path.join(@out, name)
    File.write!(path, Jason.encode_to_iodata!(map, pretty: true))
    Mix.shell().info("* wrote #{path}")
  end

  # --- SBOM: CycloneDX -> SPDX 2.3 ---------------------------------------

  @doc false
  def spdx_sbom(cdx) do
    root = cdx["metadata"]["component"]
    comps = [root | cdx["components"] || []]
    ids = Map.new(comps, &{&1["bom-ref"], spdx_id(&1)})
    build_only = for c <- comps, c["scope"] == "excluded", into: MapSet.new(), do: c["bom-ref"]
    tool = get_in(cdx, ["metadata", "tools", "components"]) |> List.wrap() |> List.first()

    %{
      "spdxVersion" => "SPDX-2.3",
      "dataLicense" => "CC0-1.0",
      "SPDXID" => "SPDXRef-DOCUMENT",
      "name" => "#{root["name"]}-#{root["version"]}",
      "documentNamespace" =>
        "https://spdx.org/spdxdocs/#{root["name"]}-#{root["version"]}-#{short_hash(cdx["components"])}",
      "creationInfo" => %{
        "created" => cdx["metadata"]["timestamp"],
        "creators" =>
          ["Tool: mix-bom", "Organization: sFractal Consulting"] ++
            if(tool, do: ["Tool: #{tool["name"]}-#{tool["version"]}"], else: []),
        "comment" => "Converted from the CycloneDX SBOM sbom.cdx.json by mix bom."
      },
      "packages" => Enum.map(comps, &spdx_package/1),
      "relationships" =>
        [
          %{
            "spdxElementId" => "SPDXRef-DOCUMENT",
            "relationshipType" => "DESCRIBES",
            "relatedSpdxElement" => ids[root["bom-ref"]]
          }
        ] ++
          for dep <- cdx["dependencies"] || [],
              on <- dep["dependsOn"] || [],
              ids[dep["ref"]] && ids[on] do
            # A build-only tool (CycloneDX scope "excluded") is a build
            # dependency of what uses it, not a runtime dependency.
            if on in build_only do
              %{
                "spdxElementId" => ids[on],
                "relationshipType" => "BUILD_DEPENDENCY_OF",
                "relatedSpdxElement" => ids[dep["ref"]]
              }
            else
              %{
                "spdxElementId" => ids[dep["ref"]],
                "relationshipType" => "DEPENDS_ON",
                "relatedSpdxElement" => ids[on]
              }
            end
          end
    }
  end

  defp spdx_package(c) do
    dist =
      Enum.find(c["externalReferences"] || [], &(&1["type"] == "distribution"))

    %{
      "SPDXID" => spdx_id(c),
      "name" => c["name"],
      "versionInfo" => c["version"] || "NOASSERTION",
      "downloadLocation" => (dist && dist["url"]) || "NOASSERTION",
      "filesAnalyzed" => false,
      "licenseConcluded" => "NOASSERTION",
      "licenseDeclared" => license(c["licenses"]),
      "copyrightText" => "NOASSERTION"
    }
    |> put_if("description", c["description"])
    |> put_if("externalRefs", purl_ref(c["purl"]))
    |> put_if("checksums", checksums(c["hashes"]))
  end

  # A license "id" must be an SPDX identifier, which never contains a space.
  # The sbom package copies some Hex metadata as-is (yamerl: "BSD 2-Clause"),
  # which makes the file invalid; such a value is kept as a license name instead.
  @doc false
  def fix_license_ids(cdx) do
    update_in(cdx, ["components"], fn comps ->
      for c <- comps || [] do
        case c["licenses"] do
          nil ->
            c

          ls ->
            Map.put(
              c,
              "licenses",
              Enum.map(ls, fn
                %{"license" => %{"id" => id} = l} = x ->
                  if String.contains?(id, " "),
                    do: %{x | "license" => l |> Map.delete("id") |> Map.put("name", id)},
                    else: x

                x ->
                  x
              end)
            )
        end
      end
    end)
  end

  defp spdx_id(c),
    do:
      "SPDXRef-Package-" <>
        String.replace("#{c["name"]}-#{c["version"]}", ~r/[^A-Za-z0-9.-]/, "-")

  defp purl_ref(nil), do: nil

  defp purl_ref(purl),
    do: [
      %{
        "referenceCategory" => "PACKAGE-MANAGER",
        "referenceType" => "purl",
        "referenceLocator" => purl
      }
    ]

  defp checksums(hashes) do
    case for(%{"alg" => "SHA-256", "content" => h} <- hashes || [], do: h) do
      [h | _] -> [%{"algorithm" => "SHA256", "checksumValue" => h}]
      [] -> nil
    end
  end

  # One declared license id or expression is copied; anything else is NOASSERTION,
  # so the SPDX file never claims more than the CycloneDX file says.
  defp license([%{"license" => %{"id" => id}}]), do: id
  defp license([%{"expression" => e}]), do: e
  defp license(_), do: "NOASSERTION"

  # --- AIBOM ----------------------------------------------------------------

  @doc false
  def cdx_aibom(ai, version) do
    by = ai["directed_by"]

    body = %{
      "bomFormat" => "CycloneDX",
      "specVersion" => "1.6",
      "version" => 1,
      "metadata" => %{
        "timestamp" => ai["recorded"],
        "authors" => [%{"name" => by["name"]}],
        "supplier" => %{"name" => by["organization"]},
        "component" => site_component(version),
        "properties" => [
          %{
            "name" => "fgtida:aibom:directed-by",
            "value" => "#{by["name"]} (#{by["organization"]})"
          }
        ]
      },
      "components" =>
        for c <- ai["components"] do
          %{
            "bom-ref" => "ai:" <> c["id"],
            "type" => if(c["kind"] == "model", do: "machine-learning-model", else: "application"),
            "name" => c["name"],
            "version" => c["version"],
            "description" => c["role"],
            "properties" => [%{"name" => "fgtida:aibom:kind", "value" => c["kind"]}]
          }
          |> put_if("supplier", c["supplier"] && %{"name" => c["supplier"]})
        end,
      "dependencies" => [
        %{
          "ref" => "site:fgtida_terminology",
          "dependsOn" => Enum.map(ai["components"], &("ai:" <> &1["id"]))
        }
      ]
    }

    Map.put(body, "serialNumber", "urn:uuid:" <> uuid(body))
  end

  defp site_component(version),
    do: %{
      "bom-ref" => "site:fgtida_terminology",
      "type" => "application",
      "name" => "fgtida_terminology",
      "version" => version,
      "description" => "FG-TIDA Terminology site"
    }

  @doc false
  def spdx_aibom(ai, version) do
    base = "https://spdx.org/spdxdocs/fgtida_terminology-aibom-#{version}"
    ci = "_:creationinfo"
    person = "#{base}/agent/directed-by"
    org = "#{base}/agent/anthropic"
    site = "#{base}/package/site"
    el = fn c -> "#{base}/#{c["kind"]}/#{c["id"]}" end
    by = ai["directed_by"]

    items =
      for c <- ai["components"] do
        %{
          "type" => if(c["kind"] == "model", do: "ai_AIPackage", else: "software_Package"),
          "spdxId" => el.(c),
          "creationInfo" => ci,
          "name" => c["name"],
          "software_packageVersion" => c["version"],
          "description" => c["role"],
          "software_primaryPurpose" => if(c["kind"] == "model", do: "model", else: "application")
        }
        |> put_if("suppliedBy", c["supplier"] == "Anthropic" && org)
      end

    rels =
      for {c, i} <- Enum.with_index(ai["components"]) do
        %{
          "type" => "Relationship",
          "spdxId" => "#{base}/relationship/#{i}",
          "creationInfo" => ci,
          "from" => site,
          "relationshipType" => "usesTool",
          "to" => [el.(c)]
        }
      end

    agents = [
      %{
        "type" => "Person",
        "spdxId" => person,
        "creationInfo" => ci,
        "name" => "#{by["name"]} (#{by["organization"]})"
      },
      %{"type" => "Organization", "spdxId" => org, "creationInfo" => ci, "name" => "Anthropic"}
    ]

    site_pkg = %{
      "type" => "software_Package",
      "spdxId" => site,
      "creationInfo" => ci,
      "name" => "fgtida_terminology",
      "software_packageVersion" => version,
      "description" => "FG-TIDA Terminology site",
      "software_primaryPurpose" => "application"
    }

    elements = [site_pkg | items] ++ rels

    doc = %{
      "type" => "SpdxDocument",
      "spdxId" => "#{base}/document",
      "creationInfo" => ci,
      "name" => "fgtida_terminology AIBOM #{version}",
      "profileConformance" => ["core", "software"],
      "rootElement" => [site],
      "element" => Enum.map(agents ++ elements, & &1["spdxId"])
    }

    %{
      "@context" => "https://spdx.org/rdf/3.0.1/spdx-context.jsonld",
      "@graph" =>
        [
          %{
            "type" => "CreationInfo",
            "@id" => ci,
            "specVersion" => "3.0.1",
            "created" => ai["recorded"],
            "createdBy" => [person]
          }
        ] ++ agents ++ elements ++ [doc]
    }
  end

  # --- helpers -------------------------------------------------------------

  defp put_if(map, _k, v) when v in [nil, false], do: map
  defp put_if(map, k, v), do: Map.put(map, k, v)

  defp short_hash(term),
    do:
      :crypto.hash(:sha256, :erlang.term_to_binary(term))
      |> Base.encode16(case: :lower)
      |> binary_part(0, 12)

  # A stable, version-4-shaped UUID derived from the content, so an unchanged
  # AIBOM regenerates byte for byte.
  defp uuid(term) do
    <<a::32, b::16, _::4, c::12, _::2, d::14, e::48, _::binary>> =
      :crypto.hash(:sha256, Jason.encode!(term))

    <<a::32, b::16, 4::4, c::12, 2::2, d::14, e::48>>
    |> Base.encode16(case: :lower)
    |> then(fn h ->
      [
        binary_part(h, 0, 8),
        binary_part(h, 8, 4),
        binary_part(h, 12, 4),
        binary_part(h, 16, 4),
        binary_part(h, 20, 12)
      ]
      |> Enum.join("-")
    end)
  end
end
