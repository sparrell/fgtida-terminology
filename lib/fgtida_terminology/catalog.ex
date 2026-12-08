defmodule FgtidaTerminology.Catalog do
  @moduledoc """
  The read model the site serves: one group's data loaded from `data/<group>/`,
  indexed for search, term pages, cross-links and the bibliography.

  The files stay the source of truth. The catalog is cached in `:persistent_term` and
  rebuilt when any file under the group directory changes (checked by modification
  time on each `get/0`) or this module is recompiled, so an edited YAML file shows on the next page load.
  """

  alias FgtidaTerminology.Terms.Store

  defstruct [
    :dir,
    :group,
    :stamp,
    terms: [],
    by_slug: %{},
    by_entry_id: %{},
    bib: %{},
    bib_list: [],
    hidden: [],
    ladder: [],
    off_ladder: [],
    link_regex: nil,
    link_targets: %{},
    work_products: [],
    usage: %{},
    bodies: %{},
    a5_list: nil,
    licences: %{},
    licence_list: []
  ]

  @doc "The catalog for the configured group directory."
  def get, do: get(dir())

  def get(dir) do
    key = {__MODULE__, dir}
    stamp = stamp(dir)

    case :persistent_term.get(key, nil) do
      %__MODULE__{stamp: ^stamp} = c ->
        c

      _ ->
        c = build(dir, stamp)
        :persistent_term.put(key, c)
        c
    end
  end

  def dir do
    Application.get_env(:fgtida_terminology, :data_dir, "data/fgtida")
    |> Path.expand()
  end

  defp stamp(dir) do
    Path.wildcard(Path.join(dir, "**/*.yaml"))
    |> Enum.map(fn p -> {p, File.stat!(p, time: :posix).mtime} end)
    # The code version is part of the key, so a recompiled catalog never serves a stale index.
    |> then(&{__MODULE__.module_info(:md5), &1})
    |> :erlang.phash2()
  end

  @doc "Build a catalog from a directory (no cache)."
  def build(dir, stamp \\ nil) do
    {data, errors} = Store.load(dir)
    if errors != [], do: raise("catalog: #{dir} has load errors: #{inspect(errors)}")

    group = data.group || %{}
    hidden = list(group["hidden"])

    terms =
      data.terms
      |> Enum.map(fn {_path, t} -> term(t, hidden) end)
      |> Enum.sort_by(&String.downcase(&1.term))

    bib_list =
      data.bibliography
      |> Enum.map(&bib_entry/1)
      |> Enum.sort_by(&String.downcase(&1.key))

    by_entry_id =
      for t <- terms, e <- t.entries, into: %{}, do: {e.id, {t.slug, e}}

    {regex, targets} = link_index(terms)

    usage =
      for u <- list(is_map(data.usage) && data.usage["work_products"]),
          is_map(u),
          into: %{},
          do: {u["id"], MapSet.new(list(u["terms"]))}

    work_products =
      for wp <- list(data.work_products),
          is_map(wp),
          do: %{id: wp["id"], title: wp["title"], scanned?: Map.has_key?(usage, wp["id"])}

    licence_list =
      for l <- list(data.licences), is_map(l), is_binary(l["key"]) do
        %{
          key: l["key"],
          anchor: "licence-" <> Store.slugify(l["key"]),
          name: l["name"] || l["key"],
          url: blank_nil(l["url"]),
          allows: blank_nil(l["allows"])
        }
      end

    %__MODULE__{
      dir: dir,
      group: group,
      stamp: stamp,
      terms: terms,
      by_slug: Map.new(terms, &{&1.slug, &1}),
      by_entry_id: by_entry_id,
      bib: Map.new(bib_list, &{&1.key, &1}),
      bib_list: bib_list,
      hidden: hidden,
      ladder: list(group["ladder"]),
      off_ladder: list(group["off_ladder"]),
      link_regex: regex,
      link_targets: targets,
      work_products: work_products,
      usage: usage,
      bodies: body_map(data.bodies),
      a5_list: a5_list(data.bodies),
      licences: Map.new(licence_list, &{&1.key, &1}),
      licence_list: licence_list
    }
  end

  defp term(t, hidden) do
    entries =
      t["entries"]
      |> list()
      |> Enum.map(&entry(&1, hidden))

    %{
      term: t["term"],
      slug: t["slug"],
      abbreviation: blank_nil(t["abbreviation"]),
      entries: entries
    }
  end

  defp entry(e, hidden) do
    status = e["status"]

    %{
      id: e["id"],
      kind: e["kind"] || "definition",
      text: e["text"] || "",
      origin: e["origin"],
      clause: blank_nil(e["clause"]),
      citation: blank_nil(e["citation"]),
      source_notes: list(e["source_notes"]),
      editor_notes: list(e["editor_notes"]),
      status: status,
      hidden?: status in hidden,
      superseded_by: blank_nil(e["superseded_by"]),
      attributions: list(e["attributions"]),
      status_history: list(e["status_history"]),
      see: if(is_map(e["see"]), do: e["see"], else: %{})
    }
  end

  defp bib_entry(b) do
    %{
      key: b["key"],
      anchor: anchor(b["key"]),
      citation: b["citation"] || "",
      publisher: blank_nil(b["publisher"]),
      url: blank_nil(b["url"]),
      draft?: b["draft"] == true,
      missing?: b["missing"] == true
    }
  end

  @doc "The HTML id of a bibliography entry on /bibliography."
  def anchor(key), do: "bib-" <> Store.slugify(key || "")

  @doc "Entries a reader sees by default."
  def visible(entries), do: Enum.reject(entries, & &1.hidden?)

  # ---------- cross-link index

  # Every term's display form (and abbreviation) maps to a link target: the definition
  # itself when the term has exactly one visible definition, otherwise the term page.
  # The regex lists phrases longest first, so "trust anchor" wins over "trust".
  defp link_index(terms) do
    targets =
      for t <- terms,
          phrase <- Enum.reject([t.term, t.abbreviation], &is_nil/1),
          into: %{} do
        {String.downcase(phrase), %{slug: t.slug, href: term_href(t)}}
      end

    # "entity" is also matched as "entities"; s/es plurals are handled in the regex.
    targets =
      Enum.reduce(targets, targets, fn {p, tgt}, acc ->
        if String.ends_with?(p, "y") and String.length(p) > 2,
          do: Map.put_new(acc, String.slice(p, 0..-2//1) <> "ies", tgt),
          else: acc
      end)

    {phrase_regex(Map.keys(targets)), targets}
  end

  def term_href(t) do
    case Enum.filter(visible(t.entries), &(&1.kind == "definition")) do
      [one] -> "/terms/#{t.slug}##{one.id}"
      _ -> "/terms/#{t.slug}"
    end
  end

  @doc """
  A case-insensitive whole-word regex over phrases, longest first. A plural "s" or "es"
  is part of the match, so "trust anchors" is one mention of "trust anchor" and never
  falls back to "trust".
  """
  def phrase_regex([]), do: nil

  def phrase_regex(phrases) do
    alts =
      phrases
      |> Enum.uniq()
      |> Enum.sort_by(&{-String.length(&1), &1})
      |> Enum.map_join("|", &(&1 |> Regex.escape() |> String.replace(~r/(\\\s)+/, "[\\s-]+")))

    # A hyphen joins words: "FG-EAI" is one word, so "EAI" never matches inside it,
    # while "real person" also matches "real-person".
    Regex.compile!(
      "(?<![\\p{L}\\p{N}-])(?:#{alts})(?:e?s)?(?![\\p{L}\\p{N}]|-[\\p{L}\\p{N}])",
      "iu"
    )
  end

  @doc "The link target for a matched mention, singular or plural."
  def target_for(targets, mention) do
    raw = String.downcase(mention)
    m = if Map.has_key?(targets, raw), do: raw, else: String.replace(raw, ~r/[\s-]+/u, " ")

    targets[m] ||
      (String.ends_with?(m, "es") && targets[String.slice(m, 0..-3//1)]) ||
      (String.ends_with?(m, "s") && targets[String.slice(m, 0..-2//1)]) || nil
  end

  @doc "Where a `see` target (a definition id or a term slug) points."
  def see_href(c, target) do
    cond do
      Map.has_key?(c.by_entry_id, target) ->
        {slug, _} = c.by_entry_id[target]
        "/terms/#{slug}##{target}"

      Map.has_key?(c.by_slug, target) ->
        "/terms/#{target}"

      true ->
        nil
    end
  end

  # ---------- options for the search filters

  def statuses(c), do: c.ladder ++ c.off_ladder

  def sources(c) do
    for(t <- c.terms, e <- t.entries, is_binary(e.origin), do: e.origin)
    |> Enum.uniq()
    |> Enum.sort_by(&String.downcase/1)
  end

  @doc "Publishers recorded in the bibliography for sources the entries cite (the body filter)."
  def bodies(c) do
    for(t <- c.terms, e <- t.entries, p = body_of(c, e), is_binary(p), do: p)
    |> Enum.uniq()
    |> Enum.sort_by(&String.downcase/1)
  end

  @doc "The publisher of an entry's source as recorded; nil for a new term or an unrecorded publisher."
  def body_of(c, e) do
    case c.bib[e.origin] do
      %{publisher: p} when is_binary(p) -> p
      _ -> nil
    end
  end

  # ---------- bodies: ITU-T A.5 status and licence, set once per body

  defp body_map(%{"bodies" => bs}) when is_list(bs) do
    for b <- bs, is_map(b), is_binary(b["name"]), into: %{} do
      {b["name"],
       %{a5: b["a5"] == true, note: blank_nil(b["note"]), licence: blank_nil(b["licence"])}}
    end
  end

  defp body_map(_), do: %{}

  defp a5_list(%{"a5_list" => %{"url" => url, "read" => read}}) when is_binary(url),
    do: %{url: url, read: to_string(read)}

  defp a5_list(_), do: nil

  @doc """
  Whether an entry's source comes from a body ITU-T may reference under Recommendation
  ITU-T A.5: true or false for a source in the bibliography, nil for a new entry. Only a
  publisher recorded in bodies.yaml with `a5: true` is true; nothing is guessed.
  """
  def a5(c, e) do
    case c.bib[e.origin] do
      nil -> nil
      %{publisher: p} -> match?(%{a5: true}, c.bodies[p])
    end
  end

  @doc "The licence recorded for the body of an entry's source, or nil."
  def licence_of(c, e) do
    with %{publisher: p} when is_binary(p) <- c.bib[e.origin],
         %{licence: key} when is_binary(key) <- c.bodies[p] do
      c.licences[key]
    else
      _ -> nil
    end
  end

  @doc "The scanned work products that use a term, per usage.yaml."
  def used_by(c, slug), do: Enum.filter(scanned_work_products(c), &used_in?(c, &1.id, slug))

  @doc "Work products that have been scanned, for the used-in filter."
  def scanned_work_products(c), do: Enum.filter(c.work_products, & &1.scanned?)

  @doc "Whether a term is used by a work product, per usage.yaml."
  def used_in?(c, wp_id, slug), do: MapSet.member?(Map.get(c.usage, wp_id, MapSet.new()), slug)

  def contributors(c), do: attribution_values(c, "contributor")
  def contributions(c), do: attribution_values(c, "contribution")

  defp attribution_values(c, field) do
    for(
      t <- c.terms,
      e <- t.entries,
      a <- e.attributions,
      is_map(a),
      v = a[field],
      is_binary(v),
      do: v
    )
    |> Enum.uniq()
    |> Enum.sort()
  end

  @doc "Terms citing a bibliography key, for the bibliography page."
  def cited_by(c, key) do
    for t <- c.terms,
        Enum.any?(t.entries, &(&1.origin == key or String.contains?(&1.text, "[" <> key <> "]"))),
        do: t
  end

  defp list(l) when is_list(l), do: l
  defp list(_), do: []

  defp blank_nil(s) when is_binary(s), do: if(String.trim(s) == "", do: nil, else: s)
  defp blank_nil(_), do: nil
end
