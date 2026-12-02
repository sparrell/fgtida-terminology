defmodule FgtidaTerminology.Terms.Store do
  @moduledoc """
  The on-disk shape of a group's data, `data/<group>/`:

      group.yaml          settings: status ladder, off-ladder statuses, key prefix, output path
      bibliography.yaml   list of sources
      terms/<slug>.yaml   one term and its entries

  Reading goes through `YamlSafe`; writing goes through `YamlEmit` with a fixed key order,
  so the files diff cleanly.
  """

  alias FgtidaTerminology.Terms.{YamlSafe, YamlEmit}

  def slugify(s) do
    s
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/u, "-")
    |> String.trim("-")
  end

  @doc "Load a group directory. Returns `{data, errors}`; errors carry file and line."
  def load(dir) do
    {group, e1} = load_one(Path.join(dir, "group.yaml"))
    {bib, e2} = load_one(Path.join(dir, "bibliography.yaml"))

    {terms, e3} =
      dir
      |> Path.join("terms/*.yaml")
      |> Path.wildcard()
      |> Enum.sort()
      |> Enum.reduce({[], []}, fn path, {ts, es} ->
        case YamlSafe.load_file(path) do
          {:ok, t} -> {[{path, t} | ts], es}
          {:error, e} -> {ts, [e | es]}
        end
      end)

    {%{dir: dir, group: group, bibliography: bib || [], terms: Enum.reverse(terms)},
     e1 ++ e2 ++ Enum.reverse(e3)}
  end

  defp load_one(path) do
    case YamlSafe.load_file(path) do
      {:ok, data} -> {data, []}
      {:error, e} -> {nil, [e]}
    end
  end

  # ---------- encoding (records from the importer use atom keys we created, never input-derived)

  def encode_term(t) do
    YamlEmit.encode([
      {"term", t.term},
      {"slug", t.slug},
      {"abbreviation", t.abbreviation},
      {"entries", Enum.map(t.entries, &entry_pairs/1)}
    ])
  end

  defp entry_pairs(e) do
    [
      {"id", e.id},
      {"kind", e.kind},
      {"text", e.text},
      {"origin", e.origin},
      {"clause", e.clause},
      {"citation", e.citation},
      {"source_notes", e.source_notes},
      {"editor_notes", e.editor_notes},
      {"status", "contributed"},
      {"attributions", e.attributions},
      {"status_history", e.history}
    ]
  end

  def encode_bibliography(entries) do
    entries
    |> Enum.sort_by(&String.downcase(&1.key))
    |> Enum.map(fn b ->
      [
        {"key", b.key},
        {"citation", b.citation},
        {"publisher", b[:publisher]},
        {"url", b.url},
        {"draft", if(b.draft, do: true, else: nil)},
        {"missing", if(b[:missing], do: true, else: nil)}
      ]
    end)
    |> YamlEmit.encode()
  end
end
