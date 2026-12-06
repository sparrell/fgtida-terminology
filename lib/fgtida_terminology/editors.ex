defmodule FgtidaTerminology.Editors do
  @moduledoc """
  The hand-kept list of people who may propose or approve changes.

  It is YAML kept outside the repository, so no address is ever committed. In production
  it is the `FGTIDA_EDITORS_YAML` secret (the `:editors_yaml` app setting), so it is not
  in the image either (ISC-204). Otherwise it is a file: the `:editors_file` app setting,
  else `FGTIDA_EDITORS_FILE`, else `~/.config/fgtida-terminology/editors.yaml`. Each entry has `name`, `email`,
  `organization` and `role` (`maintainer` or `proposer`).

  The file is read on every lookup, so editing it takes effect at the next request. A
  missing or unreadable file means nobody can sign in; reading the site is unaffected.
  """

  alias FgtidaTerminology.Terms.YamlSafe

  @roles ~w(maintainer proposer)

  def path do
    Application.get_env(:fgtida_terminology, :editors_file) ||
      System.get_env("FGTIDA_EDITORS_FILE") ||
      Path.expand("~/.config/fgtida-terminology/editors.yaml")
  end

  @doc """
  Refuse to start with an editor list secret that is not a YAML list (ISC-204). The
  message names the setting and the parse error's line, never the secret's text.
  """
  def check! do
    case Application.get_env(:fgtida_terminology, :editors_yaml) do
      nil ->
        :ok

      yaml ->
        case YamlSafe.load_string(yaml, "FGTIDA_EDITORS_YAML") do
          {:ok, list} when is_list(list) ->
            :ok

          {:ok, _} ->
            raise "FGTIDA_EDITORS_YAML is not a list of editors"

          {:error, e} ->
            raise "FGTIDA_EDITORS_YAML is not valid YAML (line #{e[:line] || "?"})"
        end
    end
  end

  @doc "Every valid entry, as maps with atom keys. Invalid entries are skipped."
  def all do
    case load() do
      {:ok, list} when is_list(list) -> for e <- list, ed = entry(e), ed != nil, do: ed
      _ -> []
    end
  end

  defp load do
    case Application.get_env(:fgtida_terminology, :editors_yaml) do
      yaml when is_binary(yaml) -> YamlSafe.load_string(yaml, "FGTIDA_EDITORS_YAML")
      _ -> if File.exists?(path()), do: YamlSafe.load_file(path()), else: :none
    end
  end

  @doc "The editor with this address (case ignored), or nil."
  def find(email) when is_binary(email) do
    e = normalize(email)
    Enum.find(all(), &(normalize(&1.email) == e))
  end

  def find(_), do: nil

  def normalize(email), do: email |> String.trim() |> String.downcase()

  defp entry(%{"name" => n, "email" => m, "role" => r} = e)
       when is_binary(n) and is_binary(m) and r in @roles do
    %{name: n, email: m, organization: e["organization"], role: r}
  end

  defp entry(_), do: nil
end
