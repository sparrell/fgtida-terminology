defmodule FgtidaTerminology.Search do
  @moduledoc """
  Search over a catalog. The query is plain text matched case-insensitively as a
  substring (never compiled as a regex), capped at `max_query/0` characters. Filters
  (status, source, body, a5, contributor, contribution, used_in, use) combine with the query and with each other.

  Status `""` means the default view (everything not hidden); `"all"` includes hidden
  entries; any other value is one exact status.
  """

  alias FgtidaTerminology.Catalog

  @max_query 200
  def max_query, do: @max_query

  @filters ~w(status source body a5 legal contributor contribution used_in use)

  @doc "Normalize URL params into a search spec."
  def params(p) when is_map(p) do
    q =
      (p["q"] || "")
      |> to_string()
      |> String.slice(0, @max_query)
      |> String.trim()

    Map.new(@filters, fn f -> {f, p[f] |> to_string() |> String.slice(0, @max_query)} end)
    |> Map.put("q", q)
  end

  def params(_), do: params(%{})

  def active?(spec), do: Enum.any?(["q" | @filters], &(spec[&1] not in [nil, ""]))

  @doc """
  Returns `[%{term: term, entries: entries, name_match?: bool}]`, best first: exact
  term, then terms starting with the query, then terms containing it, then terms
  matched only through their entries.
  """
  def run(%Catalog{} = c, spec) do
    q = String.downcase(spec["q"] || "")

    c.terms
    |> Enum.filter(&term_used?(c, &1, spec["used_in"]))
    |> Enum.filter(&term_use?(c, &1, spec["use"]))
    |> Enum.flat_map(fn t ->
      entries = Enum.filter(t.entries, &entry_passes_filters?(c, &1, spec))
      name_match? = q != "" and name_match?(t, q)

      shown =
        cond do
          entries == [] -> []
          q == "" or name_match? -> entries
          true -> Enum.filter(entries, &entry_matches?(&1, q))
        end

      if shown == [],
        do: [],
        else: [
          %{term: t, entries: shown, name_match?: name_match?, rank: rank(t, q, name_match?)}
        ]
    end)
    |> Enum.sort_by(&{&1.rank, String.downcase(&1.term.term)})
  end

  defp rank(_t, "", _), do: 0

  defp rank(t, q, true) do
    names = names(t)

    cond do
      q in names -> 0
      Enum.any?(names, &String.starts_with?(&1, q)) -> 1
      true -> 2
    end
  end

  defp rank(_t, _q, false), do: 3

  defp names(t),
    do: Enum.reject([t.term, t.abbreviation], &is_nil/1) |> Enum.map(&String.downcase/1)

  defp name_match?(t, q), do: Enum.any?(names(t), &String.contains?(&1, q))

  defp entry_matches?(e, q) do
    fields =
      [e.text, e.origin, e.clause, e.citation, e.status] ++
        e.source_notes ++
        e.editor_notes ++
        Enum.flat_map(e.attributions, fn a ->
          [a["contributor"], a["organization"], a["contribution"]]
        end)

    Enum.any?(fields, fn f -> is_binary(f) and String.contains?(String.downcase(f), q) end)
  end

  defp term_used?(_c, _t, u) when u in [nil, ""], do: true
  defp term_used?(c, t, u), do: Catalog.used_in?(c, u, t.slug)

  # In use: a term some scanned work product uses; unused: one none uses.
  defp term_use?(c, t, "used"), do: Catalog.used_by(c, t.slug) != []
  defp term_use?(c, t, "unused"), do: Catalog.used_by(c, t.slug) == []
  defp term_use?(_c, _t, _), do: true

  # A.5: yes or no as recorded for the source's body; a new entry has no source and never passes.
  defp a5_ok?(c, e, "yes"), do: Catalog.a5(c, e) == true
  defp a5_ok?(c, e, "no"), do: Catalog.a5(c, e) == false
  defp a5_ok?(_c, _e, _), do: true

  # Legal text: only a source marked so in the bibliography passes.
  defp legal_ok?(c, e, "yes"), do: Catalog.legal(c, e) != nil
  defp legal_ok?(_c, _e, _), do: true

  # The body filter passes a source at the chosen body or anywhere below it.
  defp body_ok?(_c, _e, f) when f in [nil, ""], do: true

  defp body_ok?(c, e, f) do
    case Catalog.body_of(c, e) do
      nil -> false
      b -> Catalog.under?(c, b, f)
    end
  end

  # The body is the one recorded for the source; an entry with none never passes.
  defp entry_passes_filters?(c, e, spec) do
    status_ok?(e, spec["status"]) and
      eq?(spec["source"], e.origin) and
      body_ok?(c, e, spec["body"]) and
      a5_ok?(c, e, spec["a5"]) and
      legal_ok?(c, e, spec["legal"]) and
      attr?(e, "contributor", spec["contributor"]) and
      attr?(e, "contribution", spec["contribution"])
  end

  defp status_ok?(e, s) when s in [nil, ""], do: not e.hidden?
  defp status_ok?(_e, "all"), do: true
  defp status_ok?(e, s), do: e.status == s

  defp eq?(f, _v) when f in [nil, ""], do: true
  defp eq?(f, v), do: f == v

  defp attr?(_e, _field, f) when f in [nil, ""], do: true
  defp attr?(e, field, f), do: Enum.any?(e.attributions, &(&1[field] == f))

  def count_entries(results), do: Enum.reduce(results, 0, &(length(&1.entries) + &2))
end
