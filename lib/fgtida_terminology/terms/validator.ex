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

  def validate_dir(dir) do
    {data, load_errors} = Store.load(dir)
    load_errors ++ validate(data)
  end

  def validate(%{group: group, bibliography: bib, terms: terms, dir: dir} = data) do
    gfile = Path.join(dir, "group.yaml")
    bfile = Path.join(dir, "bibliography.yaml")

    {statuses, gerrs} = check_group(group, gfile)
    {keys, berrs} = check_bib(bib, bfile)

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

    gerrs ++
      berrs ++
      dup_errs ++
      term_errs ++ usage_errs(Map.get(data, :work_products), Map.get(data, :usage), slugs, dir)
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

    head ++ Enum.flat_map(list(t["entries"]), &check_entry(&1, path, statuses, keys, targets))
  end

  defp check_term(_, path, _, _, _), do: [err(path, "a term file must be a mapping")]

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

  defp to_s(v) when is_binary(v), do: v
  defp to_s(%Date{} = d), do: Date.to_iso8601(d)
  defp to_s(v) when is_integer(v), do: Integer.to_string(v)
  defp to_s(_), do: ""
end
