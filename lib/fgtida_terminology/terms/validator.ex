defmodule FgtidaTerminology.Terms.Validator do
  @moduledoc """
  Checks a group's data. Returns a list of `%{file, line, message}`; empty means valid.

  Every value read from YAML is treated as untrusted: keys stay strings, and a wrong type
  is reported, never raised.
  """

  alias FgtidaTerminology.Terms.Store

  @kinds ~w(definition provision undefined)
  @attribution_fields ~w(contributor organization date contribution)
  @history_fields ~w(status date by)

  # F22: pointers to versions of an entry's source in other languages (field `multilingual`). English is the entry itself,
  # so only the other five ITU official languages are allowed. Site-only: no export reads them.
  @multilingual_langs ~w(ar es fr ru zh)
  @multilingual_fields ~w(lang label link source contributor)
  @contribution_no ~r/\AFG-[A-Z0-9]+(-[A-Z0-9]+)*-\d+\z/
  @label_max 200

  def validate_dir(dir) do
    {data, load_errors} = Store.load(dir)
    load_errors ++ validate(data)
  end

  @body_id ~r/\A[a-z0-9][a-z0-9-]*(\.[a-z0-9][a-z0-9-]*)*\z/

  def validate(%{group: group, bibliography: bib, terms: terms, dir: dir} = data) do
    gfile = Path.join(dir, "group.yaml")
    bfile = Path.join(dir, "bibliography.yaml")

    {statuses, gerrs} = check_group(group, gfile)
    {keys, berrs} = check_bib(bib, bfile)
    hierarchy_errs = check_bib_bodies(bib, bfile, Map.get(data, :bodies))

    all_ids =
      for {_p, t} <- terms,
          is_map(t),
          e <- list(t["entries"]),
          is_map(e),
          is_binary(e["id"]),
          do: e["id"]

    slugs =
      for {_p, t} <- terms, is_map(t), is_binary(t["slug"]), into: MapSet.new(), do: t["slug"]

    targets = MapSet.union(MapSet.new(all_ids), slugs)

    dup_errs =
      all_ids
      |> Enum.frequencies()
      |> Enum.filter(fn {_, n} -> n > 1 end)
      |> Enum.map(fn {id, n} -> err(dir, "definition id #{inspect(id)} is used #{n} times") end)

    term_errs =
      Enum.flat_map(terms, fn {path, t} -> check_term(t, path, statuses, keys, targets) end)

    # Every body a source names, with the bodies above it: a listed body must be one of these.
    publishers =
      for b <- list(bib),
          is_map(b),
          name = if(str?(b["body"]), do: b["body"], else: b["publisher"]),
          str?(name),
          id <- ancestors(name),
          into: MapSet.new(),
          do: id

    {licence_keys, lerrs} =
      check_licences(Map.get(data, :licences), Path.join(dir, "licences.yaml"))

    body_errs =
      check_bodies(
        Map.get(data, :bodies),
        Path.join(dir, "bodies.yaml"),
        publishers,
        licence_keys
      )

    gerrs ++
      berrs ++
      hierarchy_errs ++
      dup_errs ++
      term_errs ++
      lerrs ++
      body_errs ++ usage_errs(Map.get(data, :work_products), Map.get(data, :usage), slugs, dir)
  end

  # work_products.yaml and usage.yaml are optional; when present they must be well formed
  # and usage may name only listed work products and existing terms.
  defp usage_errs(wps, usage, slugs, dir) do
    wfile = Path.join(dir, "work_products.yaml")
    ufile = Path.join(dir, "usage.yaml")

    wp_errs = Enum.map(FgtidaTerminology.Usage.check(wps), &err(wfile, &1))

    u_errs =
      if wp_errs == [],
        do: Enum.map(FgtidaTerminology.Usage.check_usage(usage, wps, slugs), &err(ufile, &1)),
        else: []

    wp_errs ++ u_errs
  end

  # ---------- bodies and licences (both optional)

  defp check_licences(nil, _file), do: {MapSet.new(), []}

  defp check_licences(ls, file) when is_list(ls) do
    errs =
      ls
      |> Enum.with_index(1)
      |> Enum.flat_map(fn
        {l, i} when is_map(l) ->
          [
            unless(str?(l["key"]), do: err(file, "licence #{i}: key is required")),
            unless(str?(l["name"]),
              do: err(file, "licence #{i} (#{l["key"]}): name is required")
            ),
            unless(l["allows"] == nil or is_binary(l["allows"]),
              do: err(file, "licence #{i} (#{l["key"]}): allows must be text")
            ),
            unless(
              l["url"] == nil or
                (is_binary(l["url"]) and String.starts_with?(l["url"], ["https://", "http://"])),
              do: err(file, "licence #{i} (#{l["key"]}): url must be http(s)")
            )
          ]
          |> Enum.reject(&is_nil/1)

        {_, i} ->
          [err(file, "licence #{i} must be a mapping")]
      end)

    keys = for l <- ls, is_map(l), str?(l["key"]), do: l["key"]
    {MapSet.new(keys), errs ++ dup_errs(keys, file, "licence key")}
  end

  defp check_licences(_, file), do: {MapSet.new(), [err(file, "licences.yaml must be a list")]}

  defp check_bodies(nil, _file, _publishers, _licences), do: []

  defp check_bodies(%{} = doc, file, publishers, licences) do
    bodies = doc["bodies"]
    a5_list = doc["a5_list"]

    head =
      [
        unless(is_list(bodies), do: err(file, "bodies must be a list")),
        unless(
          a5_list == nil or
            (is_map(a5_list) and str?(a5_list["url"]) and str?(to_s(a5_list["read"]))),
          do: err(file, "a5_list needs a url and the date it was read")
        )
      ]
      |> Enum.reject(&is_nil/1)

    ids = body_ids(doc)

    each =
      bodies
      |> list()
      |> Enum.with_index(1)
      |> Enum.flat_map(fn
        {b, i} when is_map(b) ->
          label = "body #{i} (#{inspect(b["name"])})"
          id = b["id"]
          key = if str?(id), do: id, else: b["name"]
          parent = if str?(id), do: FgtidaTerminology.Catalog.parent_of(id)

          [
            unless(str?(b["name"]), do: err(file, "body #{i}: name is required")),
            unless(id == nil or (is_binary(id) and id =~ @body_id),
              do:
                err(
                  file,
                  "#{label}: id must be a dotted lower-case path such as itu.t.sg17"
                )
            ),
            if(parent && not MapSet.member?(ids, parent),
              do: err(file, "#{label}: parent #{inspect(parent)} is not listed")
            ),
            # A body below another may leave a5 out: the value above it applies.
            unless(is_boolean(b["a5"]) or (b["a5"] == nil and parent != nil),
              do: err(file, "#{label}: a5 must be true or false")
            ),
            unless(b["jurisdiction"] == nil or str?(b["jurisdiction"]),
              do: err(file, "#{label}: jurisdiction must be text")
            ),
            if(str?(key) and not MapSet.member?(publishers, key),
              do:
                err(
                  file,
                  "#{label}: no bibliography entry has publisher or body #{inspect(key)}, or one below it"
                )
            ),
            unless(b["note"] == nil or is_binary(b["note"]),
              do: err(file, "#{label}: note must be text")
            ),
            unless(b["licence"] == nil or MapSet.member?(licences, b["licence"]),
              do:
                err(
                  file,
                  "#{label}: licence #{inspect(b["licence"])} is not a key in licences.yaml"
                )
            )
          ]
          |> Enum.reject(&is_nil/1)

        {_, i} ->
          [err(file, "body #{i} must be a mapping")]
      end)

    names = for b <- list(bodies), is_map(b), str?(b["name"]), do: b["name"]
    id_list = for b <- list(bodies), is_map(b), str?(b["id"]), do: b["id"]
    head ++ each ++ dup_errs(names, file, "body") ++ dup_errs(id_list, file, "body id")
  end

  defp check_bodies(_, file, _, _),
    do: [err(file, "bodies.yaml must be a mapping with a bodies list")]

  defp body_ids(%{"bodies" => bs}) when is_list(bs),
    do: for(b <- bs, is_map(b), str?(b["id"]), into: MapSet.new(), do: b["id"])

  defp body_ids(_), do: MapSet.new()

  # "itu.t.sg17" -> itu.t.sg17, itu.t, itu. A free-text publisher is only itself.
  defp ancestors(name) do
    if name =~ @body_id do
      parts = String.split(name, ".")
      for n <- length(parts)..1//-1, do: parts |> Enum.take(n) |> Enum.join(".")
    else
      [name]
    end
  end

  # ---------- a source's place in the hierarchy, and the legal-text mark

  defp check_bib_bodies(bib, file, bodies_doc) when is_list(bib) do
    ids = body_ids(bodies_doc)

    by_id =
      for b <- list(is_map(bodies_doc) && bodies_doc["bodies"]),
          is_map(b),
          str?(b["id"]),
          into: %{},
          do: {b["id"], b}

    jurisdiction? = fn id ->
      Enum.any?(ancestors(id), fn a -> is_map(by_id[a]) and str?(by_id[a]["jurisdiction"]) end)
    end

    bib
    |> Enum.with_index(1)
    |> Enum.flat_map(fn
      {b, i} when is_map(b) ->
        label = "entry #{i} (#{b["key"]})"
        body = b["body"]

        [
          unless(body == nil or (is_binary(body) and MapSet.member?(ids, body)),
            do: err(file, "#{label}: body #{inspect(body)} is not an id in bodies.yaml")
          ),
          if(body != nil and b["publisher"] != nil,
            do: err(file, "#{label}: has both body and publisher; keep body")
          ),
          if(body == nil and b["publisher"] != nil and MapSet.size(ids) > 0,
            do: err(file, "#{label}: publisher is not used in this group; use body")
          ),
          unless(b["legal"] in [nil, true, false],
            do: err(file, "#{label}: legal must be true or false")
          ),
          if(b["legal"] == true and not (is_binary(body) and jurisdiction?.(body)),
            do:
              err(
                file,
                "#{label}: marked legal but no jurisdiction is recorded at or above its body"
              )
          )
        ]
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end)
  end

  defp check_bib_bodies(_, _, _), do: []

  defp dup_errs(values, file, what) do
    for {v, n} <- Enum.frequencies(values),
        n > 1,
        do: err(file, "#{what} #{inspect(v)} is listed #{n} times")
  end

  defp err(file, msg), do: %{file: file, line: nil, message: msg}

  defp list(l) when is_list(l), do: l
  defp list(_), do: []

  defp str?(s), do: is_binary(s) and String.trim(s) != ""

  # ---------- group

  defp check_group(g, file) when is_map(g) do
    ladder = g["ladder"]
    off = g["off_ladder"] || []

    errs =
      [
        unless(is_list(ladder) and ladder != [] and Enum.all?(ladder, &str?/1),
          do: err(file, "ladder must be a non-empty list of statuses")
        ),
        unless(is_list(off) and Enum.all?(off, &str?/1),
          do: err(file, "off_ladder must be a list of statuses")
        ),
        unless(str?(g["key_prefix"]), do: err(file, "key_prefix is required")),
        unless(str?(g["output_path"]), do: err(file, "output_path is required")),
        if(str?(g["tr_editor"]),
          do: err(file, "tr_editor must stay empty until the group appoints one")
        )
      ]
      |> Enum.reject(&is_nil/1)

    statuses =
      if is_list(ladder) and is_list(off), do: MapSet.new(ladder ++ off), else: MapSet.new()

    {statuses, errs}
  end

  defp check_group(_, file), do: {MapSet.new(), [err(file, "group.yaml must be a mapping")]}

  # ---------- bibliography

  defp check_bib(bib, file) when is_list(bib) do
    errs =
      bib
      |> Enum.with_index()
      |> Enum.flat_map(fn
        {b, i} when is_map(b) ->
          [
            unless(str?(b["key"]) and String.starts_with?(b["key"], "b-"),
              do: err(file, "entry #{i + 1}: key must start with b-")
            ),
            unless(str?(b["citation"]),
              do: err(file, "entry #{i + 1} (#{b["key"]}): citation is required")
            ),
            unless(b["draft"] in [nil, true, false],
              do: err(file, "entry #{i + 1}: draft must be true or false")
            ),
            unless(b["missing"] in [nil, true, false],
              do: err(file, "entry #{i + 1}: missing must be true or false")
            ),
            unless(
              b["url"] == nil or
                (is_binary(b["url"]) and String.starts_with?(b["url"], ["https://", "http://"])),
              do: err(file, "entry #{i + 1}: url must be http(s)")
            )
          ]
          |> Enum.reject(&is_nil/1)

        {_, i} ->
          [err(file, "entry #{i + 1} must be a mapping")]
      end)

    keys = for b <- bib, is_map(b), is_binary(b["key"]), do: b["key"]

    dups =
      keys
      |> Enum.frequencies()
      |> Enum.filter(fn {_, n} -> n > 1 end)
      |> Enum.map(fn {k, _} -> err(file, "bibliography key #{k} appears twice") end)

    {MapSet.new(keys), errs ++ dups}
  end

  defp check_bib(_, file), do: {MapSet.new(), [err(file, "bibliography.yaml must be a list")]}

  # ---------- terms

  defp check_term(t, path, statuses, keys, targets) when is_map(t) do
    head =
      [
        unless(str?(t["term"]), do: err(path, "term is required")),
        unless(str?(t["slug"]) and Path.basename(path, ".yaml") == t["slug"],
          do: err(path, "slug must match the file name")
        ),
        unless(is_list(t["entries"]) and t["entries"] != [],
          do: err(path, "entries must be a non-empty list")
        )
      ]
      |> Enum.reject(&is_nil/1)

    own = for e <- list(t["entries"]), is_map(e), is_binary(e["id"]), do: e["id"]

    head ++
      Enum.flat_map(list(t["entries"]), &check_entry(&1, path, statuses, keys, targets)) ++
      Enum.flat_map(list(t["entries"]), &check_superseded(&1, path, own))
  end

  defp check_term(_, path, _, _, _), do: [err(path, "a term file must be a mapping")]

  # superseded_by links a replaced entry to the one that replaced it, within the same term.
  defp check_superseded(%{"superseded_by" => by} = e, path, own) when not is_nil(by) do
    id = e["id"]

    [
      unless(e["status"] == "superseded",
        do: err(path, "#{inspect(id)}: superseded_by needs the status superseded")
      ),
      unless(is_binary(by) and by != id and by in own,
        do: err(path, "#{inspect(id)}: superseded_by must name another entry of the same term")
      )
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp check_superseded(_, _, _), do: []

  defp check_entry(e, path, statuses, keys, targets) when is_map(e) do
    id = e["id"]
    at = fn msg -> err(path, "#{inspect(id)}: #{msg}") end

    [
      unless(str?(id), do: err(path, "an entry has no id")),
      unless(e["kind"] in @kinds, do: at.("kind must be one of #{Enum.join(@kinds, ", ")}")),
      unless(
        is_binary(e["text"]) and
          (e["kind"] == "undefined" or str?(e["text"]) or
             (e["kind"] == "provision" and str?(e["citation"]))),
        do: at.("text is required (a provision may omit it only when it has a citation)")
      ),
      unless(str?(e["origin"]) and (e["origin"] == "new" or e["origin"] in keys),
        do: at.("origin #{inspect(e["origin"])} is neither new nor a bibliography key")
      ),
      unless(e["status"] in statuses,
        do: at.("status #{inspect(e["status"])} is not on the group's ladder")
      ),
      unless(Enum.all?(list(e["source_notes"]) ++ list(e["editor_notes"]), &is_binary/1),
        do: at.("notes must be strings")
      )
    ]
    |> Enum.reject(&is_nil/1)
    |> Kernel.++(check_inline_refs(e, at, keys))
    |> Kernel.++(check_attributions(e, at))
    |> Kernel.++(check_history(e, at, statuses))
    |> Kernel.++(check_see(e, at, targets))
    |> Kernel.++(check_multilingual(e, at, keys))
  end

  defp check_entry(_, path, _, _, _), do: [err(path, "an entry must be a mapping")]

  defp check_inline_refs(e, at, keys) do
    texts = [e["text"] | list(e["source_notes"]) ++ list(e["editor_notes"])]

    for k <- FgtidaTerminology.Terms.Importer.inline_refs(texts),
        k not in keys,
        do: at.("inline reference [#{k}] has no bibliography entry")
  end

  defp check_attributions(e, at) do
    attrs = list(e["attributions"])

    cond do
      e["status"] == "contributed" and attrs == [] ->
        [at.("a contributed entry needs at least one attribution")]

      true ->
        for a <- attrs,
            f <- @attribution_fields,
            not (is_map(a) and str?(to_s(a[f]))),
            do: at.("attribution is missing #{f}")
    end
  end

  defp check_history(e, at, statuses) do
    hist = list(e["status_history"])

    missing =
      for h <- hist,
          f <- @history_fields,
          not (is_map(h) and str?(to_s(h[f]))),
          do: at.("status_history entry is missing #{f}")

    bad =
      for h <- hist,
          is_map(h),
          h["status"] not in statuses,
          do: at.("status_history status #{inspect(h["status"])} is not on the ladder")

    empty = if hist == [], do: [at.("status_history is empty")], else: []
    empty ++ missing ++ bad
  end

  defp check_see(e, at, targets) do
    case e["see"] do
      nil ->
        []

      m when is_map(m) ->
        for {_phrase, target} <- m,
            target not in targets,
            do: at.("see target #{inspect(target)} does not exist")

      _ ->
        [at.("see must be a mapping of phrase to definition id or term slug")]
    end
  end

  defp check_multilingual(%{"translations" => _}, at, _keys),
    do: [at.("the field translations is now called multilingual")]

  defp check_multilingual(e, at, keys) do
    case Map.fetch(e, "multilingual") do
      :error ->
        []

      {:ok, items} when is_list(items) ->
        dupes =
          for {lang, n} <-
                items |> Enum.filter(&is_map/1) |> Enum.map(& &1["lang"]) |> Enum.frequencies(),
              n > 1,
              is_binary(lang),
              do: at.("multilingual lang #{inspect(lang)} appears more than once")

        Enum.flat_map(items, &check_multilingual_item(&1, at, keys)) ++ dupes

      _ ->
        [at.("multilingual must be a list")]
    end
  end

  defp check_multilingual_item(t, at, keys) when is_map(t) do
    unknown = t |> Map.keys() |> Enum.reject(&(&1 in @multilingual_fields)) |> Enum.sort()

    [
      unless(t["lang"] in @multilingual_langs,
        do:
          at.(
            "multilingual lang #{inspect(t["lang"])} must be one of #{Enum.join(@multilingual_langs, ", ")}"
          )
      ),
      unless(https?(t["link"]), do: at.("multilingual link must be an https URL")),
      unless(
        str?(t["source"]) and (t["source"] in keys or Regex.match?(@contribution_no, t["source"])),
        do:
          at.(
            "multilingual source #{inspect(t["source"])} is neither a bibliography key nor a contribution number"
          )
      ),
      unless(
        is_nil(t["label"]) or
          (is_binary(t["label"]) and str?(t["label"]) and String.length(t["label"]) <= @label_max and
             not String.contains?(t["label"], ["\n", "\r"])),
        do: at.("multilingual label must be one line of at most #{@label_max} characters")
      ),
      unless(
        is_nil(t["contributor"]) or
          (is_binary(t["contributor"]) and str?(t["contributor"]) and
             String.length(t["contributor"]) <= @label_max and
             not String.contains?(t["contributor"], ["\n", "\r"])),
        do: at.("multilingual contributor must be one line of at most #{@label_max} characters")
      ),
      unless(unknown == [], do: at.("multilingual has unknown field #{Enum.join(unknown, ", ")}"))
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp check_multilingual_item(_, at, _),
    do: [at.("a multilingual item must be a mapping with lang, link and source")]

  defp https?(s) when is_binary(s) do
    case URI.parse(s) do
      %URI{scheme: "https", host: h} when is_binary(h) and h != "" -> true
      _ -> false
    end
  end

  defp https?(_), do: false

  defp to_s(v) when is_binary(v), do: v
  defp to_s(%Date{} = d), do: Date.to_iso8601(d)
  defp to_s(v) when is_integer(v), do: Integer.to_string(v)
  defp to_s(_), do: ""
end
