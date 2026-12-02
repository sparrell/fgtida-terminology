defmodule FgtidaTerminology.Terms.YamlSafe do
  @moduledoc """
  Loads YAML from untrusted files without creating atoms, with size and depth limits.

  Keys stay strings. A malformed or oversized file returns `{:error, %{file, line, message}}`
  instead of raising.
  """

  @max_bytes 1_000_000
  @max_depth 32

  def max_bytes, do: @max_bytes
  def max_depth, do: @max_depth

  @spec load_file(Path.t()) :: {:ok, term()} | {:error, map()}
  def load_file(path) do
    case File.stat(path) do
      {:ok, %{size: size}} when size > @max_bytes ->
        {:error,
         %{
           file: path,
           line: nil,
           message: "file is #{size} bytes, over the #{@max_bytes}-byte limit"
         }}

      {:ok, _} ->
        path |> File.read!() |> load_string(path)

      {:error, reason} ->
        {:error,
         %{file: path, line: nil, message: "cannot read file: #{:file.format_error(reason)}"}}
    end
  end

  @spec load_string(binary(), Path.t()) :: {:ok, term()} | {:error, map()}
  def load_string(text, path \\ "<string>") do
    cond do
      byte_size(text) > @max_bytes ->
        {:error, %{file: path, line: nil, message: "over the #{@max_bytes}-byte limit"}}

      not String.valid?(text) ->
        {:error, %{file: path, line: nil, message: "not valid UTF-8"}}

      true ->
        parse(text, path)
    end
  end

  defp parse(text, path) do
    case YamlElixir.read_all_from_string(text) do
      {:ok, [doc]} ->
        check_depth(doc, path)

      {:ok, []} ->
        {:ok, nil}

      {:ok, _many} ->
        {:error, %{file: path, line: nil, message: "file holds more than one YAML document"}}

      {:error, %{line: line, message: msg}} ->
        {:error, %{file: path, line: line, message: msg}}

      {:error, other} ->
        {:error, %{file: path, line: nil, message: inspect(other)}}
    end
  rescue
    e ->
      {:error, %{file: path, line: nil, message: "YAML parser error: " <> Exception.message(e)}}
  catch
    kind, reason ->
      {:error, %{file: path, line: nil, message: "YAML parser #{kind}: #{inspect(reason)}"}}
  end

  defp check_depth(doc, path) do
    if depth(doc) > @max_depth,
      do: {:error, %{file: path, line: nil, message: "nested deeper than #{@max_depth} levels"}},
      else: {:ok, doc}
  end

  defp depth(m) when is_map(m),
    do: 1 + Enum.reduce(m, 0, fn {_k, v}, acc -> max(acc, depth(v)) end)

  defp depth(l) when is_list(l), do: 1 + Enum.reduce(l, 0, fn v, acc -> max(acc, depth(v)) end)
  defp depth(_), do: 0
end
