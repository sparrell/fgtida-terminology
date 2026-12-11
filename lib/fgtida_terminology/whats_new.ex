defmodule FgtidaTerminology.WhatsNew do
  @moduledoc """
  The release list on the home page (F23, issue 22), read from `data/whatsnew.yaml`.
  The file is read when the app compiles, so the production image needs no data path.
  Credit is by issue number only: an entry has no field that could name a person.
  """

  alias FgtidaTerminology.Terms.YamlSafe

  @source "data/whatsnew.yaml"
  @external_resource @source
  @raw (case YamlSafe.load_file(@source) do
          {:ok, data} -> data
          {:error, e} -> raise "#{@source}: #{inspect(e)}"
        end)

  @fields ~w(version date issue summary howto)

  @doc "True when `version` has at least one line (ISC-319)."
  def listed?(version), do: Enum.any?(entries(), &(&1.version == version))

  @doc "The entries, newest first. Raises if the file is malformed (the tests catch that)."
  def entries do
    case parse(@raw) do
      {:ok, es} -> es
      {:error, msg} -> raise "#{@source}: #{msg}"
    end
  end

  @doc "Checks and converts raw entries; `{:ok, entries}` or `{:error, reason}`."
  def parse(raw) when is_list(raw) do
    howtos = Enum.map(FgtidaTerminologyWeb.HowtoHTML.pages(), & &1.slug)

    with {:ok, es} <- collect(raw, howtos),
         :ok <- descending(es) do
      {:ok, es}
    end
  end

  def parse(_), do: {:error, "must be a list"}

  defp collect(raw, howtos) do
    Enum.reduce_while(raw, {:ok, []}, fn item, {:ok, acc} ->
      case entry(item, howtos) do
        {:ok, e} -> {:cont, {:ok, acc ++ [e]}}
        err -> {:halt, err}
      end
    end)
  end

  defp entry(%{} = m, howtos) do
    extra = Map.keys(m) -- @fields
    date = date(m["date"])

    cond do
      extra != [] ->
        {:error, "unknown field #{Enum.join(extra, ", ")}"}

      not match?({:ok, _}, Version.parse(to_string(m["version"]))) ->
        {:error, "bad version #{inspect(m["version"])}"}

      is_nil(date) ->
        {:error, "bad date #{inspect(m["date"])}"}

      not (is_binary(m["summary"]) and String.trim(m["summary"]) != "") ->
        {:error, "summary missing"}

      # ISC-318: approval always names its ladder step
      Regex.match?(~r/(?<![-\w])approved\b/iu, m["summary"]) ->
        {:error,
         "summary says a bare approved; say maintainer-approved, WG0-approved or FG-approved"}

      not (is_nil(m["issue"]) or (is_integer(m["issue"]) and m["issue"] > 0)) ->
        {:error, "bad issue #{inspect(m["issue"])}"}

      not (is_nil(m["howto"]) or m["howto"] in howtos) ->
        {:error, "unknown how-to #{inspect(m["howto"])}"}

      true ->
        {:ok,
         %{
           version: to_string(m["version"]),
           date: date,
           issue: m["issue"],
           summary: m["summary"],
           howto: m["howto"]
         }}
    end
  end

  defp entry(_, _), do: {:error, "an entry must be a mapping"}

  defp date(%Date{} = d), do: Date.to_iso8601(d)

  defp date(s) when is_binary(s) do
    case Date.from_iso8601(s) do
      {:ok, _} -> s
      _ -> nil
    end
  end

  defp date(_), do: nil

  defp descending(es) do
    vs = Enum.map(es, &Version.parse!(&1.version))

    if Enum.chunk_every(vs, 2, 1, :discard)
       |> Enum.all?(fn [a, b] -> Version.compare(a, b) != :lt end),
       do: :ok,
       else: {:error, "versions must be newest first"}
  end
end
