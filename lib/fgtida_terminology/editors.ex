defmodule FgtidaTerminology.Editors do
  @moduledoc """
  The hand-kept list of people who may propose or approve changes.

  It is a YAML file outside the repository, so no address is ever committed: the path is
  the `:editors_file` app setting, else `FGTIDA_EDITORS_FILE`, else
  `~/.config/fgtida-terminology/editors.yaml`. Each entry has `name`, `email`,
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

  @doc "Every valid entry, as maps with atom keys. Invalid entries are skipped."
  def all do
    with true <- File.exists?(path()),
         {:ok, list} when is_list(list) <- YamlSafe.load_file(path()) do
      for e <- list, ed = entry(e), ed != nil, do: ed
    else
      _ -> []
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
