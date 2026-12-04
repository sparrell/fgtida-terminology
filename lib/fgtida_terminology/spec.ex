defmodule FgtidaTerminology.Spec do
  @moduledoc """
  Builds the Technical Specification (the glossary, ISA F14) as an FG-TIDA `spec-template`
  `src/doc` set: `index.rst` front matter and five chapters carrying the ITU TS clauses of
  FGEAI TS-Term-glossary (1 Scope, 2 References, 3 Abbreviations and acronyms,
  4 Definitions, Bibliography).

  Only `definition` entries WG0 has approved reach it: status wg0 or anything above it on
  the ladder. A term with several approved definitions lists them all, with an editor's
  note. Every slug in `group.yaml` `ts.required_terms` is listed; with no approved
  definition it reads "TBD.".
  """

  alias FgtidaTerminology.Report
  alias FgtidaTerminology.Terms.Store

  @chapters ~w(01_scope 02_references 03_abbreviations 04_definitions 05_bibliography)

  def chapters, do: @chapters

  def build(dir) do
    case Store.load(dir) do
      {_, [e | _]} -> {:error, "#{e.file}: #{e.message}"}
      {data, []} -> build_data(data)
    end
  end

  defp build_data(data) do
    group = data.group || %{}
    ts = group["ts"] || %{}
    required = ts["required_terms"] || []
    terms = Map.new(data.terms, fn {_p, t} -> {t["slug"], t} end)
    statuses = approved_statuses(group["ladder"] || [])

    case Enum.reject(required, &Map.has_key?(terms, &1)) do
      [] ->
        approved =
          for {_p, t} <- data.terms,
              e <- t["entries"] || [],
              e["kind"] == "definition",
              e["status"] in statuses,
              do: entry(t, e)

        by_slug = Enum.group_by(approved, & &1.slug)

        tbd =
          for s <- required, not Map.has_key?(by_slug, s), do: tbd(terms[s])

        several = for {_s, [e | _] = es} <- by_slug, length(es) > 1, do: e.name
        in_ts = Enum.uniq(Enum.map(approved ++ tbd, & &1.slug))
        bib = Map.new(data.bibliography, &{&1["key"], &1})
        keys = Report.cited_keys(approved)

        case Enum.reject(keys, &Map.has_key?(bib, &1)) do
          [] ->
            files = %{
              "index.rst" => index(ts, group),
              "chapters/01_scope.rst" => scope(),
              "chapters/02_references.rst" => references(),
              "chapters/03_abbreviations.rst" => abbreviations(in_ts, terms),
              "chapters/04_definitions.rst" => definitions(approved ++ tbd, by_slug),
              "chapters/05_bibliography.rst" => Report.bibliography_rst(keys, bib)
            }

            {:ok,
             %{
               files: files,
               approved: length(approved),
               tbd: Enum.map(tbd, & &1.name),
               several: Enum.sort(several),
               statuses: statuses
             }}

          unknown ->
            {:error, "cited keys with no bibliography entry: #{Enum.join(unknown, ", ")}"}
        end

      missing ->
        {:error, "ts.required_terms names terms with no file: #{Enum.join(missing, ", ")}"}
    end
  end

  # "Approved" means WG0 approved it: wg0 and every status above it on the ladder.
  defp approved_statuses(ladder), do: Enum.drop_while(ladder, &(&1 != "wg0"))

  defp entry(t, e) do
    %{
      slug: t["slug"],
      name: t["term"],
      term: display(t),
      sort: String.downcase(t["term"] || ""),
      origin: e["origin"],
      text: e["text"] || "",
      source_notes: e["source_notes"] || [],
      editor_notes: e["editor_notes"] || [],
      tbd: false
    }
  end

  defp tbd(t),
    do: %{
      slug: t["slug"],
      name: t["term"],
      term: display(t),
      sort: String.downcase(t["term"]),
      origin: "tbd",
      text: "",
      source_notes: [],
      editor_notes: [],
      tbd: true
    }

  defp display(%{"term" => t, "abbreviation" => a}) when is_binary(a) and a != "",
    do: "#{t} (#{a})"

  defp display(t), do: t["term"]

  defp new?(e), do: e.origin in [nil, "", "new"]

  # ---------- chapters

  defp index(ts, group) do
    title = ts["title"] || "Glossary"
    version = Application.spec(:fgtida_terminology, :vsn) |> to_string()

    """
    .. _chapter-overview:

    #{title}
    #{String.duplicate("=", String.length(title))}

    **Technical Specification of #{group["title"] || group["name"]}**

    Abstract
    --------

    This Technical Specification is the glossary that #{group["name"] || "the Focus Group"} uses in
    its own deliverables: the terms and definitions approved by WG0, their abbreviations and
    acronyms, and the documents they come from. It is generated from the FG-TIDA terminology
    data; terms still under discussion are in the Technical Report instead.

    History
    -------

    .. list-table::
        :header-rows: 1
        :widths: 10 26 18 14 32

        * - Version
          - Document
          - Approval
          - Focus Group
          - Working Group
        * - #{version}
          - #{title}
          - not yet approved
          - TIDA
          - WG0

    Authors
    -------

    .. list-table::
        :header-rows: 1
        :widths: 40 60

        * - Name
          - Affiliation
        * - <editor>
          - <organization>

    Keywords
    --------

    Terminology, glossary, terms, definitions, trust, identity, agentic AI.

    Note
    ----

    This is an informative ITU-T publication. Mandatory provisions, such as those found in ITU-T
    Recommendations, are outside the scope of this publication. This publication should only be
    referenced bibliographically in ITU-T Recommendations.

    .. toctree::
        :maxdepth: 3
        :numbered:
        :hidden:

    #{Enum.map_join(@chapters, "\n", &"    chapters/#{&1}")}
    """
  end

  defp scope do
    """
    .. _chapter-scope:

    Scope
    =====

    This Technical Specification provides the glossary for trust and identity for humans and
    agentic AI: the terms and definitions approved by WG0 of FG-TIDA, with their abbreviations
    and acronyms and their sources. Terms defined elsewhere are quoted with their source; terms
    defined by FG-TIDA are marked [new]. Required terms with no approved definition yet are
    listed as TBD.
    """
  end

  defp references do
    """
    .. _chapter-references-normative:

    References
    ==========

    None.
    """
  end

  defp abbreviations(slugs, terms) do
    rows =
      for s <- slugs,
          t = terms[s],
          a = t["abbreviation"],
          is_binary(a) and a != "",
          do: {a, t["term"]}

    body =
      case Enum.sort_by(Enum.uniq(rows), fn {a, _} -> String.downcase(a) end) do
        [] ->
          "None.\n"

        # An RST simple table with no header: one line per abbreviation, as in ITU texts.
        list ->
          w = list |> Enum.map(fn {a, _} -> String.length(a) end) |> Enum.max() |> max(2)
          tw = list |> Enum.map(fn {_, t} -> String.length(t) end) |> Enum.max()
          rule = String.duplicate("=", w) <> "  " <> String.duplicate("=", tw)

          rows =
            Enum.map_join(list, "\n", fn {a, t} -> String.pad_trailing(a, w) <> "  " <> t end)

          "#{rule}\n#{rows}\n#{rule}\n"
      end

    """
    .. _chapter-abbreviations:

    Abbreviations and acronyms
    ==========================

    This Technical Specification uses the following abbreviations and acronyms:

    #{body}
    """
  end

  defp definitions(entries, by_slug) do
    {elsewhere, here} = Enum.split_with(entries, &(not new?(&1)))
    sort = &Enum.sort_by(&1, fn e -> {e.sort, Report.itu_order(e.origin || "")} end)

    [
      ".. _chapter-definitions:\n\n",
      heading("Definitions", "="),
      heading("Terms defined elsewhere", "-"),
      "This Technical Specification uses the following terms defined elsewhere:\n\n",
      numbered(sort.(elsewhere), "4.1", by_slug),
      heading("Terms defined in this Technical Specification", "-"),
      if(here == [],
        do: "None.\n\n",
        else: [
          "This Technical Specification defines the following terms:\n\n",
          numbered(sort.(here), "4.2", by_slug)
        ]
      )
    ]
    |> IO.iodata_to_binary()
    |> String.trim_trailing()
    |> Kernel.<>("\n")
  end

  defp numbered(entries, prefix, by_slug) do
    entries
    |> Enum.with_index(1)
    |> Enum.map(fn {e, i} ->
      last_of_term? = Enum.at(entries, i) == nil or Enum.at(entries, i).slug != e.slug
      n = length(Map.get(by_slug, e.slug, []))

      line =
        cond do
          e.tbd -> "#{prefix}.#{i} **#{e.term}**: TBD.\n\n"
          new?(e) -> ["#{prefix}.#{i} **#{e.term}** [new]: ", String.trim(e.text), "\n\n"]
          true -> ["#{prefix}.#{i} **#{e.term}** [#{e.origin}]: ", String.trim(e.text), "\n\n"]
        end

      flag =
        if n > 1 and last_of_term?,
          do: [
            indent(
              "Editor's note: WG0 has approved #{n} definitions of #{e.name}; " <>
                "the Focus Group has not yet chosen between them."
            ),
            "\n\n"
          ],
          else: []

      [line, Enum.map(e.source_notes ++ e.editor_notes, &[indent(&1), "\n\n"]), flag]
    end)
  end

  defp heading(text, char), do: [text, "\n", String.duplicate(char, String.length(text)), "\n\n"]

  defp indent(text) do
    text
    |> String.trim()
    |> String.split("\n")
    |> Enum.map_join("\n", fn
      "" -> ""
      line -> "    " <> line
    end)
  end
end
