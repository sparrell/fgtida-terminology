defmodule FgtidaTerminology.Terms.TermYaml do
  @moduledoc """
  Writes a loaded term (string-keyed maps, as `YamlSafe` reads them) back in the committed
  key order, so a tool that changes one entry leaves every other line of the file as it was.
  `encode(load(file)) == file` holds for every committed term file (tested).
  """

  alias FgtidaTerminology.Terms.YamlEmit

  @term_keys ~w(term slug abbreviation entries)
  @entry_keys ~w(id kind text origin clause citation source_notes editor_notes see status superseded_by attributions status_history multilingual)
  @attr_keys ~w(contributor organization date contribution)
  @hist_keys ~w(status date by)
  @multilingual_keys ~w(lang label link source contributor)

  def encode(%{} = t) do
    YamlEmit.encode(
      for k <- @term_keys, Map.has_key?(t, k) do
        if k == "entries", do: {k, Enum.map(t[k] || [], &entry/1)}, else: {k, t[k]}
      end
    )
  end

  defp entry(e) do
    for k <- @entry_keys ++ extra(e, @entry_keys), Map.has_key?(e, k) do
      case k do
        "attributions" ->
          {k, Enum.map(e[k] || [], &ordered(&1, @attr_keys))}

        "status_history" ->
          {k, Enum.map(e[k] || [], &ordered(&1, @hist_keys))}

        "multilingual" ->
          {k, if(is_list(e[k]), do: Enum.map(e[k], &ordered(&1, @multilingual_keys)), else: e[k])}

        "see" ->
          {k, ordered(e[k], Map.keys(e[k] || %{}) |> Enum.sort())}

        _ ->
          {k, e[k]}
      end
    end
  end

  defp ordered(%{} = m, keys),
    do: for(k <- keys ++ extra(m, keys), Map.has_key?(m, k), do: {k, m[k]})

  defp ordered(other, _), do: other

  defp extra(m, known), do: m |> Map.keys() |> Enum.reject(&(&1 in known)) |> Enum.sort()
end
