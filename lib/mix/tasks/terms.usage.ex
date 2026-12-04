defmodule Mix.Tasks.Terms.Usage do
  @shortdoc "Work out which terms each work product uses (writes data/<group>/usage.yaml)"
  @moduledoc """
  Reads the current baseline of every work product listed in
  `data/<group>/work_products.yaml` and writes `data/<group>/usage.yaml` with the terms
  each one uses, at document level. See `FgtidaTerminology.Usage`.

      mix terms.usage [--group fgtida] [--data data]

  Exits non-zero, naming each work product it could not read, and then writes nothing.
  """
  use Mix.Task

  @impl true
  def run(args) do
    {opts, _} = OptionParser.parse!(args, strict: [group: :string, data: :string])
    dir = Path.join(opts[:data] || "data", opts[:group] || "fgtida")

    case FgtidaTerminology.Usage.run(dir) do
      {:ok, out} ->
        Mix.shell().info("terms.usage: wrote #{out}")

      {:error, msgs} ->
        for m <- msgs, do: Mix.shell().error("terms.usage: #{m}")
        Mix.shell().error("terms.usage: nothing written")
        exit({:shutdown, 1})
    end
  end
end
