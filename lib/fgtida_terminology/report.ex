defmodule FgtidaTerminology.Report do
  @moduledoc """
  Builds the terms clause and bibliography of an ITU Technical Report from a group's data.

  The output is two RST chapters in the style of FG-TIDA contributions WG0-045..048, ready to
  drop into a `spec-template` repo (whose own build numbers the sections):

    * `02_definitions.rst` — "Terms defined elsewhere" (`[b-...]` origins) and "Terms defined
      in this Technical Report" (`[new]`), each entry numbered `<clause>.1.n` / `<clause>.2.n`
    * `07_references.rst` — the bibliography, only the keys the reported entries cite, in ITU
      order

  Text, source notes and editor's notes are copied verbatim. The report carries no cover
  block and names no editor.
  """

  alias FgtidaTerminology.Terms.{Importer, Store}

  @definitions_file "02_definitions.rst"
  @references_file "07_references.rst"

  def files, do: {@definitions_file, @references_file}

  @doc """
  Select entries and render both chapters.

  Options: `:statuses` (list; default the top of the ladder), `:clause` (default 3).
  Returns `{:ok, %{definitions: rst, references: rst, count: n, keys: [..]}}` or
  `{:error, reason}`.
  """
  def build(dir, opts \\ []) do
    case Store.load(dir) do
      {_data, [e | _]} ->
        {:error, "#{e.file}: #{e.message}"}

      {data, []} ->
        with {:ok, statuses} <- statuses(data.group, opts[:statuses]),
             entries when entries != [] <- select(data, statuses) do
          clause = opts[:clause] || 3
          bib = Map.new(data.bibliography, &{&1["key"], &1})
          keys = cited_keys(entries)

          case Enum.reject(keys, &Map.has_key?(bib, &1)) do
            [] ->
              {:ok,
               %{
                 definitions: definitions_rst(entries, clause),
                 references: bibliography_rst(keys, bib, data.bodies),
                 count: length(entries),
                 keys: keys,
                 statuses: statuses,
                 missing: missing_citations(entries, keys, bib)
               }}

            unknown ->
              {:error, "cited keys with no bibliography entry: #{Enum.join(unknown, ", ")}"}
          end
        else
          [] ->
            {:error,
             "no definitions at status #{Enum.join(statuses_or_default(data.group, opts[:statuses]), ", ")}; nothing to report"}

          {:error, _} = err ->
            err
        end
    end
  end

  # ---------- selection

  defp statuses_or_default(group, nil), do: [List.last(group["ladder"] || [])]
  defp statuses_or_default(_group, list), do: list

  defp statuses(group, requested) do
    ladder = group["ladder"] || []
    hidden = group["hidden"] || group["off_ladder"] || []
    wanted = statuses_or_default(group, requested)

    cond do
      bad = Enum.find(wanted, &(&1 in hidden)) ->
        {:error, "status #{bad} is hidden and never reaches a report"}

      bad = Enum.find(wanted, &(&1 not in ladder)) ->
        {:error, "status #{bad} is not on the ladder (#{Enum.join(ladder, ", ")})"}

      true ->
        {:ok, wanted}
    end
  end

  defp select(data, statuses) do
    for {_path, t} <- data.terms,
        e <- t["entries"] || [],
        e["kind"] == "definition",
        e["status"] in statuses do
      %{
        id: e["id"],
        term: display(t),
        sort: String.downcase(t["term"] || ""),
        origin: e["origin"],
        text: e["text"] || "",
        source_notes: e["source_notes"] || [],
        editor_notes: e["editor_notes"] || []
      }
    end
    |> Enum.sort_by(&{&1.sort, itu_order(&1.origin || "")})
  end

  # Keys printed as "citation missing", each with the ids of the entries that cite it.
  defp missing_citations(entries, keys, bib) do
    for k <- keys, bib[k]["missing"] do
      ids = for e <- entries, k in cited_keys([e]), do: e.id
      {k, ids}
    end
  end

  defp display(%{"term" => term, "abbreviation" => abbr}) when is_binary(abbr) and abbr != "",
    do: "#{term} (#{abbr})"

  defp display(t), do: t["term"]

  defp new?(e), do: e.origin in [nil, "", "new"]

  @doc "Every bibliography key the entries cite: origins plus inline `[b-...]` keys."
  def cited_keys(entries) do
    entries
    |> Enum.flat_map(fn e ->
      origin = if new?(e), do: [], else: [e.origin]
      origin ++ Importer.inline_refs([e.text | e.source_notes ++ e.editor_notes])
    end)
    |> Enum.uniq()
    |> Enum.sort_by(&itu_order/1)
  end

  # ---------- ITU order: ITU-T Recommendations by series and number, then ISO and ISO/IEC by
  # number, then everything else alphabetically.

  @doc false
  def itu_order("b-" <> rest), do: itu_order(rest)

  def itu_order("ITU-T " <> rec) do
    {series, number} =
      case String.split(rec, ".", parts: 2) do
        [s, n] -> {s, n}
        [s] -> {s, ""}
      end

    {0, series, number_parts(number), rec}
  end

  def itu_order("ISO" <> _ = key) do
    n =
      case Regex.run(~r/\d+/, key) do
        [d] -> String.to_integer(d)
        nil -> 0
      end

    {1, "", [{0, n}], key}
  end

  def itu_order(key), do: {2, String.downcase(key), [], key}

  defp number_parts(s) do
    s
    |> String.split(~r/[.\-]/)
    |> Enum.map(fn p ->
      case Integer.parse(p) do
        {n, ""} -> {0, n}
        _ -> {1, String.downcase(p)}
      end
    end)
  end

  # ---------- RST

  defp definitions_rst(entries, clause) do
    {elsewhere, here} = Enum.split_with(entries, &(not new?(&1)))

    [
      ".. _chapter-definitions:\n\n",
      heading("Definitions", "="),
      heading("Terms defined elsewhere", "-"),
      "This Technical Report uses the following terms defined elsewhere:\n\n",
      numbered(elsewhere, "#{clause}.1"),
      heading("Terms defined in this Technical Report", "-"),
      if(here == [],
        do: "None.\n\n",
        else: [
          "This Technical Report defines the following terms:\n\n",
          numbered(here, "#{clause}.2")
        ]
      )
    ]
    |> IO.iodata_to_binary()
    |> String.trim_trailing()
    |> Kernel.<>("\n")
  end

  defp numbered(entries, prefix) do
    entries
    |> Enum.with_index(1)
    |> Enum.map(fn {e, i} ->
      mark = if new?(e), do: "[new]", else: "[#{e.origin}]"

      [
        "#{prefix}.#{i} **#{e.term}** #{mark}: ",
        String.trim(e.text),
        "\n\n",
        Enum.map(e.source_notes ++ e.editor_notes, &[indent(&1), "\n\n"])
      ]
    end)
  end

  @doc "The Bibliography chapter for these keys (used by the TR and the TS)."
  def bibliography_rst(keys, bib, bodies \\ nil) do
    [
      ".. _chapter-references:\n\n",
      heading("Bibliography", "="),
      case top_levels(bodies) do
        nil -> Enum.map(keys, fn k -> [bib_entry(bib[k]), "\n"] end)
        tops -> grouped(keys, bib, tops)
      end
    ]
    |> IO.iodata_to_binary()
    |> String.trim_trailing()
    |> Kernel.<>("\n")
  end

  @no_body "No body recorded"

  # One heading per top-level body, in name order, the keys under each in their given
  # order; sources with no body come last.
  defp grouped(keys, bib, tops) do
    name = fn k ->
      case bib[k]["body"] do
        b when is_binary(b) -> Map.get(tops, b |> String.split(".") |> hd(), @no_body)
        _ -> @no_body
      end
    end

    keys
    |> Enum.group_by(name)
    |> Enum.sort_by(fn {n, _} -> {n == @no_body, String.downcase(n)} end)
    |> Enum.map(fn {n, ks} ->
      [heading(n, "-"), Enum.map(ks, fn k -> [bib_entry(bib[k]), "\n"] end)]
    end)
  end

  # Top-level id => name, or nil when the group's bodies carry no ids.
  defp top_levels(%{"bodies" => bs}) when is_list(bs) do
    tops =
      for b <- bs,
          is_map(b),
          is_binary(b["id"]),
          is_binary(b["name"]),
          not String.contains?(b["id"], "."),
          into: %{},
          do: {b["id"], b["name"]}

    if tops == %{}, do: nil, else: tops
  end

  defp top_levels(_), do: nil

  defp bib_entry(b) do
    body =
      cond do
        b["missing"] -> "citation missing"
        true -> String.trim(b["citation"] || "")
      end

    url = if is_binary(b["url"]) and b["url"] != "", do: ["\n\n", indent(b["url"])], else: []
    ["[", b["key"], "]\n", indent(body), url, "\n"]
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
