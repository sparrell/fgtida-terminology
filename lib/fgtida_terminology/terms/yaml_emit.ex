defmodule FgtidaTerminology.Terms.YamlEmit do
  @moduledoc """
  Writes the data files as deterministic, diff-friendly YAML.

  Maps are written as ordered keyword-style lists `[{"key", value}, ...]` so the key order
  is fixed by the caller. Long single-line strings use a literal block (`|-`) so a GitHub
  diff shows the text plainly; everything else that is not a safe plain scalar is
  double-quoted with JSON escaping, which YAML reads back unchanged.
  """

  @doc "Encode a document. Maps must be given as lists of {key, value} tuples."
  def encode(doc),
    do: IO.iodata_to_binary(node(doc, 0)) |> String.trim_trailing() |> Kernel.<>("\n")

  defp node(pairs, indent) when is_list(pairs) and pairs != [] do
    if pairs?(pairs), do: map(pairs, indent), else: list(pairs, indent)
  end

  defp node(other, _indent), do: [scalar(other, 0), "\n"]

  defp pairs?(l), do: Enum.all?(l, &match?({k, _} when is_binary(k), &1))

  defp map(pairs, indent) do
    pad = String.duplicate(" ", indent)

    for {k, v} <- pairs, v != nil and v != [] do
      cond do
        is_list(v) and pairs?(v) -> [pad, k, ":\n", map(v, indent + 2)]
        is_list(v) -> [pad, k, ":\n", list(v, indent)]
        true -> [pad, k, ": ", scalar(v, indent + 2), "\n"]
      end
    end
  end

  defp list(items, indent) do
    pad = String.duplicate(" ", indent)

    for item <- items do
      cond do
        is_list(item) and pairs?(item) ->
          [first | rest] = Enum.reject(item, fn {_, v} -> v == nil or v == [] end)

          [
            pad,
            "- ",
            map([first], indent + 2) |> IO.iodata_to_binary() |> String.trim_leading(),
            map(rest, indent + 2)
          ]

        true ->
          [pad, "- ", scalar(item, indent + 2), "\n"]
      end
    end
  end

  defp scalar(true, _), do: "true"
  defp scalar(false, _), do: "false"
  defp scalar(n, _) when is_integer(n), do: Integer.to_string(n)

  defp scalar(s, indent) when is_binary(s) do
    cond do
      plain?(s) -> s
      block?(s) -> ["|-\n", String.duplicate(" ", indent), s]
      true -> Jason.encode!(s)
    end
  end

  @reserved ~w(true false yes no on off null ~ y n)
  defp plain?(s) do
    s != "" and String.length(s) <= 60 and Regex.match?(~r/^[A-Za-z][A-Za-z0-9 ._\/()+-]*$/, s) and
      not String.ends_with?(s, " ") and not String.contains?(s, ": ") and
      String.downcase(s) not in @reserved
  end

  defp block?(s) do
    String.length(s) > 60 and String.contains?(s, " ") and
      not String.contains?(s, ["\n", "\r", "\t"]) and
      String.trim(s) == s and
      not Regex.match?(~r/[\x00-\x1f\x7f\x{2028}\x{2029}\x{85}\x{feff}]/u, s)
  end
end
