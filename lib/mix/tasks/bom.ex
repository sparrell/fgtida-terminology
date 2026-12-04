defmodule Mix.Tasks.Bom do
  @shortdoc "Writes the site's SBOM and AIBOM, each in CycloneDX and SPDX"

  @moduledoc """
  Writes the four bill-of-materials files the About page links:

    * `priv/static/bom/sbom.cdx.json`   – software, CycloneDX 1.6 (from the `sbom` package)
    * `priv/static/bom/sbom.spdx.json`  – software, SPDX 2.3 (converted from the CycloneDX file)
    * `priv/static/bom/aibom.cdx.json`  – AI, CycloneDX 1.6
    * `priv/static/bom/aibom.spdx.json` – AI, SPDX 3.0.1 with the AI profile

  The SBOM covers what the production build uses. Both AIBOM files come from
  `data/aibom.yaml`. See `/howto/supply-chain`.

      mix bom
  """
  use Mix.Task

  @out "priv/static/bom"
  @aibom_source "data/aibom.yaml"

  @impl true
  def run(_args) do
    File.mkdir_p!(@out)
    cdx_path = Path.join(@out, "sbom.cdx.json")

    Mix.Task.run("sbom.cyclonedx", [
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

    cdx = cdx_path |> File.read!() |> Jason.decode!() |> fix_license_ids()
    write!("sbom.cdx.json", cdx)
    write!("sbom.spdx.json", spdx_sbom(cdx))

    ai = YamlElixir.read_from_file!(@aibom_source)
    version = Mix.Project.config()[:version]
    write!("aibom.cdx.json", cdx_aibom(ai, version))
    write!("aibom.spdx.json", spdx_aibom(ai, version))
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
            %{
              "spdxElementId" => ids[dep["ref"]],
              "relationshipType" => "DEPENDS_ON",
              "relatedSpdxElement" => ids[on]
            }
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
