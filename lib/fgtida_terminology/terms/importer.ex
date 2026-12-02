defmodule FgtidaTerminology.Terms.Importer do
  @moduledoc """
  Builds the term and bibliography records from submitted RST contributions.

  Inputs: a contributions directory holding `SUBMITTED.md` and one folder per package,
  plus `import/<group>/import.yaml` (contributor, organization) and
  `import/<group>/keymap.yaml` (reviewed keys for inline citations that no rule keys).

  Output is a plan (`%{terms: ..., bibliography: ..., report: ...}`); `write/2` writes it.
  The importer never guesses: anything it cannot place is in `report.unparsed` or
  `report.unkeyed`, and the mix task fails on either.
  """

  alias FgtidaTerminology.Terms.{Rst, YamlSafe, Store}

  @chapters "src/doc/chapters"

  def plan(source_dir, opts) do
    import_dir = Keyword.fetch!(opts, :import_dir)
    {:ok, cfg} = YamlSafe.load_file(Path.join(import_dir, "import.yaml"))
    keymap = load_keymap(Path.join(import_dir, "keymap.yaml"))

    contributions = submitted(source_dir)

    parsed =
      for c <- contributions do
        defs =
          Rst.definitions(
            File.read!(Path.join([source_dir, c.dir, @chapters, "02_definitions.rst"]))
          )

        refs =
          Rst.references(
            File.read!(Path.join([source_dir, c.dir, @chapters, "07_references.rst"]))
          )

        Map.merge(c, %{defs: defs, refs: refs})
      end

    attribution = fn c ->
      [
        {"contributor", cfg["contributor"]},
        {"organization", cfg["organization"]},
        {"date", c.date},
        {"contribution", c.doc}
      ]
    end

    {entries, bib, report} =
      Enum.reduce(parsed, {[], %{}, empty_report()}, fn c, {entries, bib, rep} ->
        bib = add_keyed_bib(bib, c, rep)

        {new_entries, bib, rep} =
          Enum.reduce(c.defs.entries, {[], bib, rep}, fn e, {acc, bib, rep} ->
            case resolve_source(e.source, c, keymap) do
              {:ok, src} ->
                bib = add_bib(bib, src)
                rec = entry_record(e, src, c, attribution.(c))
                {[rec | acc], bib, rep}

              {:error, why} ->
                rep =
                  update_in(
                    rep.unkeyed,
                    &[%{doc: c.doc, line: e.line, source: e.source, why: why} | &1]
                  )

                {acc, bib, rep}
            end
          end)

        rep =
          rep
          |> update_in(
            [:unparsed],
            &(&1 ++ Enum.map(c.defs.unparsed, fn {n, l} -> %{doc: c.doc, line: n, text: l} end))
          )
          |> update_in([:counts], &Map.put(&1, c.doc, length(c.defs.entries)))

        {entries ++ Enum.reverse(new_entries), bib, rep}
      end)

    {entries, bib, report} = add_manifests(entries, bib, report, import_dir)

    {terms, merges} = group_terms(entries)
    bib = mark_drafts(bib, entries)
    {bib, missing} = add_missing_refs(bib, entries)

    %{
      terms: terms,
      bibliography: bib,
      report:
        Map.merge(report, %{merged: merges, conflicts: bib_conflicts(bib), missing_refs: missing})
    }
  end

  defp empty_report, do: %{unparsed: [], unkeyed: [], counts: %{}, merged: [], conflicts: []}

  # ---------- reviewed manifests (contributions by others, in layouts the RST parser
  # does not read). One file per contribution under `import/<group>/manifests/`; its
  # text fields are verbatim from the contribution named in `source_file`, and its
  # attributions are that contribution's own authors.

  @kinds ~w(definition provision undefined)

  @doc "The manifest files under `import_dir`, in name order."
  def manifest_files(import_dir),
    do: Path.wildcard(Path.join([import_dir, "manifests", "*.yaml"])) |> Enum.sort()

  @doc "Load and check one manifest; `{:ok, map}` or `{:error, [reason]}`."
  def load_manifest(path) do
    with {:ok, m} when is_map(m) <- YamlSafe.load_file(path) do
      errs =
        [
          unless(str?(m["contribution"]), do: "contribution is required"),
          unless(str?(to_s(m["date"])), do: "date is required"),
          unless(str?(m["source_file"]), do: "source_file is required"),
          unless(
            is_list(m["attributions"]) and m["attributions"] != [] and
              Enum.all?(
                m["attributions"],
                &(str?(&1["contributor"]) and str?(&1["organization"]))
              ),
            do: "attributions need contributor and organization"
          ),
          unless(is_list(m["entries"]) and m["entries"] != [], do: "entries are required")
        ] ++
          for {e, i} <- Enum.with_index(List.wrap(m["entries"]), 1),
              msg <- manifest_entry_errors(e),
              do: "entry #{i}: #{msg}"

      case Enum.reject(errs, &is_nil/1) do
        [] -> {:ok, m}
        list -> {:error, Enum.map(list, &"#{path}: #{&1}")}
      end
    else
      {:ok, _} -> {:error, ["#{path}: a manifest must be a mapping"]}
      {:error, e} -> {:error, ["#{path}: #{inspect(e)}"]}
    end
  end

  defp manifest_entry_errors(e) when is_map(e) do
    [
      unless(str?(e["term"]), do: "term is required"),
      unless(e["kind"] in @kinds, do: "kind must be one of #{Enum.join(@kinds, ", ")}"),
      unless(str?(e["origin"]), do: "origin is required"),
      unless(is_binary(e["text"] || ""), do: "text must be a string")
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp manifest_entry_errors(_), do: ["an entry must be a mapping"]

  defp add_manifests(entries, bib, report, import_dir) do
    Enum.reduce(manifest_files(import_dir), {entries, bib, report}, fn path, {acc, bib, rep} ->
      case load_manifest(path) do
        {:error, errs} ->
          {acc, bib,
           update_in(
             rep.unparsed,
             &(&1 ++ Enum.map(errs, fn e -> %{doc: path, line: 0, text: e} end))
           )}

        {:ok, m} ->
          doc = m["contribution"]
          date = to_s(m["date"])

          bib =
            Enum.reduce(List.wrap(m["bibliography"]), bib, fn b, bib ->
              add_bib(bib, %{
                bib: %{
                  key: b["key"],
                  citation: b["citation"],
                  url: b["url"],
                  draft: b["draft"] == true,
                  publisher: b["publisher"]
                }
              })
            end)

          attributions =
            for a <- m["attributions"],
                do: [
                  {"contributor", a["contributor"]},
                  {"organization", a["organization"]},
                  {"date", date},
                  {"contribution", doc}
                ]

          new =
            for e <- m["entries"] do
              %{
                term: e["term"],
                abbreviation: e["abbreviation"],
                kind: e["kind"],
                text: normalize(e["text"] || ""),
                origin: e["origin"],
                clause: blank(to_s(e["clause"])),
                citation: e["citation"],
                source_notes: Enum.map(List.wrap(e["source_notes"]), &normalize/1),
                editor_notes: Enum.map(List.wrap(e["editor_notes"]), &normalize/1),
                attributions: attributions,
                history: [[{"status", "contributed"}, {"date", date}, {"by", doc}]],
                doc: doc,
                source_slug:
                  if(e["origin"] == "new",
                    do: "new-" <> Store.slugify(String.replace(doc, ~r/^FG-TIDA-/, "")),
                    else: nil
                  )
              }
            end

          {acc ++ new, bib, update_in(rep.counts, &Map.put(&1, doc, length(new)))}
      end
    end)
  end

  defp str?(s), do: is_binary(s) and String.trim(s) != ""
  defp to_s(nil), do: nil
  defp to_s(s) when is_binary(s), do: s
  defp to_s(%Date{} = d), do: Date.to_iso8601(d)
  defp to_s(x), do: to_string(x)

  @doc "Rows of SUBMITTED.md whose package holds a definitions chapter."
  def submitted(source_dir) do
    source_dir
    |> Path.join("SUBMITTED.md")
    |> File.read!()
    |> String.split("\n")
    |> Enum.flat_map(fn line ->
      case Regex.run(
             ~r/^\|\s*(FG-TIDA-[A-Z0-9]+-\d+)\s*\|[^|]*\|\s*([^|]+?)\.zip\s*\|\s*~?(\d{4}-\d{2}-\d{2})/,
             line
           ) do
        [_, doc, pkg, date] ->
          dir = pkg

          if File.exists?(Path.join([source_dir, dir, @chapters, "02_definitions.rst"])),
            do: [%{doc: doc, dir: dir, date: date}],
            else: []

        _ ->
          []
      end
    end)
  end

  # ---------- sources and keys

  defp load_keymap(path) do
    case YamlSafe.load_file(path) do
      {:ok, list} when is_list(list) -> list
      _ -> []
    end
  end

  @doc false
  def resolve_source(source, c, keymap) do
    cond do
      m = Regex.run(~r/^(b-[^,\]]+?)(?:,\s*(.+))?$/, source) ->
        [_, key | rest] = m
        {:ok, %{key: key, clause: List.first(rest), citation: nil, bib: nil}}

      km = longest_prefix(source, keymap) ->
        rest = String.replace_prefix(source, km["prefix"], "")

        clause =
          case Regex.run(~r/^,\s*((?:\d|Art\.|para\.|abstract|clause)[^;]*?)$/, rest) do
            [_, c] -> c
            _ -> nil
          end

        bib = %{
          key: km["key"],
          citation: km["citation"],
          url: km["url"],
          draft: km["draft"] == true,
          publisher: km["publisher"]
        }

        {:ok, %{key: km["key"], clause: clause, citation: source, bib: bib}}

      m =
          Regex.run(
            ~r/^ITU-T ([A-Z]\.[0-9][0-9.]*[0-9]) \((\d\d\/\d{4})\)(?: \\\| ISO\/IEC [0-9-]+)?(?:,\s*(.+))?$/,
            source
          ) ->
        [_, rec, ed | rest] = m
        key = "b-ITU-T #{rec}"
        bullet_bib(c, "ITU-T #{rec} (#{ed})", key, source, List.first(rest), "ITU-T")

      m =
          Regex.run(
            ~r/^(ISO(?:\/IEC)?(?:\/TR|\/TS| TR| TS)? [0-9-]+)(:\d{4})?(?:,\s*(.+))?$/,
            source
          ) ->
        [_, id, year | rest] = m
        id_no_type = String.replace(id, ~r/(\/TR|\/TS| TR| TS)/, "")
        bullet_bib(c, id <> year, "b-" <> id_no_type, source, List.first(rest), "ISO")

      true ->
        {:error, "no rule or keymap entry keys this citation"}
    end
  end

  defp bullet_bib(c, needle, key, source, clause, publisher) do
    case Enum.find(c.refs.bullets, &String.contains?(&1.text, needle)) do
      nil ->
        {:error, "no bibliography line in #{c.doc} contains #{inspect(needle)}"}

      b ->
        {cit, url} = split_url(b.text)

        bib = %{
          key: key,
          citation: cit,
          url: url,
          draft: draft_section?(b.section),
          publisher: publisher
        }

        {:ok, %{key: key, clause: blank(clause), citation: source, bib: bib}}
    end
  end

  defp draft_section?(nil), do: false
  defp draft_section?(s), do: String.contains?(String.downcase(s), "draft")

  defp split_url(text) do
    case Regex.run(~r/^(.*?),?\s*(https?:\/\/\S+?)\.?$/, text) do
      [_, cit, url] -> {cit, url}
      _ -> {text, nil}
    end
  end

  defp longest_prefix(source, keymap) do
    keymap
    |> Enum.filter(&String.starts_with?(source, &1["prefix"]))
    |> Enum.max_by(&String.length(&1["prefix"]), fn -> nil end)
  end

  defp blank(nil), do: nil
  defp blank(""), do: nil
  defp blank(s), do: s

  # ---------- bibliography

  defp add_keyed_bib(bib, c, _rep) do
    Enum.reduce(c.refs.keyed, bib, fn k, bib ->
      add_bib(bib, %{
        bib: %{key: k.key, citation: k.citation, url: k.url, draft: false, publisher: nil},
        from: c.doc
      })
    end)
  end

  defp add_bib(bib, %{bib: nil}), do: bib

  defp add_bib(bib, %{bib: b}) do
    b = %{b | citation: b.citation |> String.trim() |> String.trim_trailing(".")}

    Map.update(bib, b.key, Map.put(b, :variants, []), fn existing ->
      if existing.citation == b.citation or b.citation in existing.variants,
        do: existing,
        else: %{existing | variants: existing.variants ++ [b.citation]}
    end)
  end

  @inline_ref ~r/\[(b-[^\]\n]+)\]/u

  @doc "Every [b-...] key cited inside the given texts (an entry's text and notes)."
  def inline_refs(texts),
    do: for(t <- texts, is_binary(t), [_, k] <- Regex.scan(@inline_ref, t), uniq: true, do: k)

  # A key cited inline (usually inside a NOTE quoted from the source) that no
  # contribution's bibliography lists. It becomes an entry marked missing, so the
  # validator passes and the gap stays visible; its citation is never guessed.
  defp add_missing_refs(bib, entries) do
    cited =
      for e <- entries,
          k <- inline_refs([e.text | e.source_notes ++ e.editor_notes]),
          reduce: %{} do
        acc -> Map.update(acc, k, [e.doc], &Enum.uniq(&1 ++ [e.doc]))
      end

    missing = for {k, docs} <- cited, not Map.has_key?(bib, k), do: %{key: k, docs: docs}

    bib =
      Enum.reduce(missing, bib, fn %{key: k, docs: docs}, bib ->
        Map.put(bib, k, %{
          key: k,
          citation: "Cited in #{Enum.join(docs, ", ")} but not listed in its bibliography",
          url: nil,
          draft: false,
          publisher: nil,
          missing: true,
          variants: []
        })
      end)

    {bib, Enum.sort_by(missing, & &1.key)}
  end

  defp mark_drafts(bib, entries) do
    draft_keys =
      for e <- entries, String.starts_with?(e.text, "[DRAFT]"), into: MapSet.new(), do: e.origin

    Map.new(bib, fn {k, v} -> {k, if(k in draft_keys, do: %{v | draft: true}, else: v)} end)
  end

  defp bib_conflicts(bib),
    do: for({k, %{variants: [_ | _] = v} = b} <- bib, do: %{key: k, kept: b.citation, other: v})

  # ---------- entries and terms

  defp entry_record(e, src, c, attribution) do
    {term, abbr} = split_abbreviation(e.term)
    {editor, source_notes} = Enum.split_with(e.notes, &editor_note?/1)
    text = normalize(e.text)

    kind =
      cond do
        e.section == "Related provisions" -> "provision"
        text == "(no definition)" -> "undefined"
        true -> "definition"
      end

    %{
      term: term,
      abbreviation: abbr,
      kind: kind,
      text: if(kind == "undefined", do: "", else: text),
      origin: src.key,
      clause: src.clause,
      citation: src.citation,
      source_notes: Enum.map(source_notes, &normalize/1),
      editor_notes: Enum.map(editor, &normalize/1),
      attributions: [attribution],
      history: [[{"status", "contributed"}, {"date", c.date}, {"by", c.doc}]],
      doc: c.doc
    }
  end

  @doc ~S|True for the editor's note, not the source's: "[Editor's Note] ..." or "Editor's note: ...", either apostrophe, any case.|
  def editor_note?(n), do: Regex.match?(~r/^\s*\[?\s*editor['’]s\s+note/iu, n)

  def normalize(s), do: s |> String.split(~r/\s+/u, trim: true) |> Enum.join(" ")

  def split_abbreviation(t) do
    case Regex.run(~r/^(.+) \(([^()\s]+)\)$/, t) do
      [_, term, abbr] -> {term, abbr}
      _ -> {t, nil}
    end
  end

  defp group_terms(entries) do
    {terms, merges} =
      entries
      |> Enum.reduce({%{}, []}, fn e, {acc, merges} ->
        slug = Store.slugify(e.term)

        Map.get(acc, slug, %{term: e.term, abbreviation: e.abbreviation, slug: slug, entries: []})
        |> then(fn t ->
          case Enum.find_index(t.entries, &same_definition?(&1, e)) do
            nil ->
              {Map.put(acc, slug, %{
                 t
                 | entries: t.entries ++ [e],
                   abbreviation: t.abbreviation || e.abbreviation
               }), merges}

            i ->
              merged = Enum.at(t.entries, i)

              merged = %{
                merged
                | attributions: merged.attributions ++ e.attributions,
                  history: merged.history ++ e.history
              }

              {Map.put(acc, slug, %{t | entries: List.replace_at(t.entries, i, merged)}),
               [%{term: slug, docs: [merged.doc, e.doc]} | merges]}
          end
        end)
      end)

    terms =
      Map.new(terms, fn {slug, t} -> {slug, %{t | entries: assign_ids(slug, t.entries)}} end)

    {terms, Enum.reverse(merges)}
  end

  defp same_definition?(a, b),
    do: a.origin == b.origin and a.clause == b.clause and a.text == b.text and a.kind == b.kind

  defp assign_ids(slug, entries) do
    {out, _} =
      Enum.map_reduce(entries, MapSet.new(), fn e, used ->
        base = slug <> "-" <> source_slug(e)
        id = unique(base, e, used)
        {Map.put(e, :id, id), MapSet.put(used, id)}
      end)

    out
  end

  defp source_slug(%{source_slug: s}) when is_binary(s), do: s

  defp source_slug(e) do
    key = e.origin |> String.replace_prefix("b-", "") |> String.replace(~r/^ITU-T /, "")

    year =
      case e.citation && Regex.run(~r/\((?:\d\d\/)?(\d{4})\)/, e.citation) do
        [_, y] -> "-" <> y
        _ -> ""
      end

    Store.slugify(key) <> year
  end

  defp unique(base, e, used) do
    cond do
      base not in used ->
        base

      e.clause && (base <> "-" <> Store.slugify(e.clause)) not in used ->
        base <> "-" <> Store.slugify(e.clause)

      true ->
        Enum.find(2..999, &((base <> "-#{&1}") not in used)) |> then(&(base <> "-#{&1}"))
    end
  end

  # ---------- write

  @doc "Write term files and the bibliography for `group` under `data_dir`."
  def write(%{terms: terms, bibliography: bib}, data_dir) do
    terms_dir = Path.join(data_dir, "terms")
    File.mkdir_p!(terms_dir)

    for {slug, t} <- terms do
      File.write!(Path.join(terms_dir, slug <> ".yaml"), Store.encode_term(t))
    end

    File.write!(
      Path.join(data_dir, "bibliography.yaml"),
      Store.encode_bibliography(Map.values(bib))
    )

    :ok
  end
end
