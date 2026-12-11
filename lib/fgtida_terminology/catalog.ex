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

    bodies = body_map(data.bodies)

    bib_list =
      data.bibliography
      |> Enum.map(&bib_entry(&1, bodies))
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
      bodies: bodies,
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
      multilingual: Enum.filter(list(e["multilingual"]), &is_map/1),
      status_history: list(e["status_history"]),
      see: if(is_map(e["see"]), do: e["see"], else: %{})
    }
  end

  # A source names its body by `body: <id>`; the older free-text `publisher` is read as a
  # body with no place in a hierarchy. `publisher` is the body's name as shown.
  defp bib_entry(b, bodies) do
    body = blank_nil(b["body"]) || blank_nil(b["publisher"])

    %{
      key: b["key"],
      anchor: anchor(b["key"]),
      citation: b["citation"] || "",
      body: body,
      publisher: body && ((bodies[body] && bodies[body].name) || body),
      legal?: b["legal"] == true,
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

  @doc """
  The bodies the entries' sources sit at or below (the body filter), each parent before
  its children, siblings in name order.
  """
  def bodies(c) do
    for(t <- c.terms, e <- t.entries, b = body_of(c, e), is_binary(b), id <- chain(c, b), do: id)
    |> Enum.uniq()
    |> Enum.sort_by(fn id -> c |> body_path(id) |> Enum.map(&sort_key/1) end)
  end

  # Name order with a number counted as a number: "Study Group 2" before "Study Group 11".
  defp sort_key(name) do
    name
    |> String.downcase()
    |> then(&Regex.replace(~r/\d+/, &1, fn n -> String.pad_leading(n, 8, "0") end))
  end

  @doc "The body filter's choices: `{label, id}`, a child's label set in under its parent."
  def body_options(c) do
    for id <- bodies(c) do
      depth = length(chain(c, id)) - 1
      {String.duplicate("\u00A0\u00A0\u00A0", depth) <> body_name(c, id), id}
    end
  end

  @doc "The body of an entry's source: its id; nil for a new term or a source with none recorded."
  def body_of(c, e) do
    case c.bib[e.origin] do
      %{body: b} when is_binary(b) -> b
      _ -> nil
    end
  end

  @doc "A body and the bodies above it, nearest first. A body not in bodies.yaml stands alone."
  def chain(_c, nil), do: []

  def chain(c, id) do
    case c.bodies[id] do
      %{parent: p} when is_binary(p) -> [id | chain(c, p)]
      _ -> [id]
    end
  end

  @doc "Whether a body is the given one or sits anywhere below it."
  def under?(c, id, ancestor), do: ancestor in chain(c, id)

  @doc "The top-level body above a body (or the body itself)."
  def root(c, id), do: c |> chain(id) |> List.last()

  def body_name(c, id), do: (c.bodies[id] && c.bodies[id].name) || id

  @doc "A body's names from the top level down."
  def body_path(c, id), do: c |> chain(id) |> Enum.reverse() |> Enum.map(&body_name(c, &1))

  # The nearest value of a field at or above a body.
  defp inherited(c, id, field) do
    Enum.find_value(chain(c, id), fn b ->
      case c.bodies[b] do
        %{^field => v} when v != nil -> {:ok, v}
        _ -> nil
      end
    end)
    |> case do
      {:ok, v} -> v
      nil -> nil
    end
  end

  @doc "The jurisdiction recorded at or above a body, or nil."
  def jurisdiction(c, id), do: inherited(c, id, :jurisdiction)

  @doc """
  For an entry whose source is marked a legal text: `%{jurisdiction: text}`; nil otherwise.
  Only the mark on the source counts. Nothing is inferred from the body.
  """
  def legal(c, e) do
    case c.bib[e.origin] do
      %{legal?: true} = b -> legal_of(c, b)
      _ -> nil
    end
  end

  @doc ~s(The tag as shown: "legal text: <jurisdiction>".)
  def legal_label(%{jurisdiction: j}) when is_binary(j), do: "legal text: " <> j
  def legal_label(_), do: "legal text"

  @doc "The same for a bibliography entry."
  def legal_of(c, %{legal?: true, body: body}), do: %{jurisdiction: jurisdiction(c, body)}
  def legal_of(_c, _b), do: nil

  # ---------- bodies: ITU-T A.5 status and licence, set once per body

  # Keyed by id. A body with no `id` (the older flat form) is keyed by its name and has no
  # parent. `a5` is nil where the body records none, so the value above it applies.
  defp body_map(%{"bodies" => bs}) when is_list(bs) do
    ids = for b <- bs, is_map(b), is_binary(b["id"]), into: MapSet.new(), do: b["id"]

    for b <- bs, is_map(b), is_binary(b["name"]), into: %{} do
      id = if is_binary(b["id"]), do: b["id"], else: b["name"]

      {id,
       %{
         id: id,
         name: b["name"],
         parent: is_binary(b["id"]) && parent_id(b["id"], ids),
         a5: if(is_boolean(b["a5"]), do: b["a5"]),
         note: blank_nil(b["note"]),
         licence: blank_nil(b["licence"]),
         jurisdiction: blank_nil(b["jurisdiction"])
       }}
    end
  end

  defp body_map(_), do: %{}

  @doc "The id above a dotted id, or nil for a top-level one."
  def parent_of(id) when is_binary(id) do
    case id |> String.split(".") |> Enum.drop(-1) do
      [] -> nil
      parts -> Enum.join(parts, ".")
    end
  end

  defp parent_id(id, ids) do
    p = parent_of(id)
    if p && MapSet.member?(ids, p), do: p, else: nil
  end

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
      %{body: b} -> inherited(c, b, :a5) == true
    end
  end

  @doc "The licence recorded for the body of an entry's source, or nil."
  def licence_of(c, e) do
    with %{body: b} when is_binary(b) <- c.bib[e.origin],
         key when is_binary(key) <- inherited(c, b, :licence) do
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
