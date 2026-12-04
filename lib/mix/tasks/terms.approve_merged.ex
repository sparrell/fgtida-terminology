defmodule Mix.Tasks.Terms.ApproveMerged do
  @shortdoc "Mark entries from merged site-proposal pull requests maintainer-approved"
  @moduledoc """
  Reads merged pull requests labelled `site-proposal` (through `gh`) and moves each entry
  they list from contributed to maintainer-approved, dated the merge day. Run it on an
  up-to-date `main`, then commit the change. A second run changes nothing.

      mix terms.approve_merged [--data data/fgtida]
  """
  use Mix.Task

  @impl true
  def run(argv) do
    {opts, _} = OptionParser.parse!(argv, strict: [data: :string])
    Mix.Task.run("app.config")
    dir = opts[:data] || "data/fgtida"

    case FgtidaTerminology.Proposals.approve_merged(dir) do
      {:ok, []} ->
        Mix.shell().info("nothing to approve")

      {:ok, hits} ->
        for {id, n} <- hits,
            do: Mix.shell().info("maintainer-approved #{id} (pull request ##{n})")

      {:error, msg} ->
        Mix.raise(msg)
    end
  end
end
