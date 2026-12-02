defmodule Mix.Tasks.Terms.Validate do
  @shortdoc "Validate the term data for every group (or --group NAME)"
  @moduledoc """
  Checks schema, unique ids, bibliography keys, statuses, attributions and `see` targets.

      mix terms.validate [--group fgtida] [--data data]

  Exits non-zero, listing each problem with its file, when anything is wrong.
  """
  use Mix.Task

  alias FgtidaTerminology.Terms.Validator

  @impl true
  def run(args) do
    {opts, _} = OptionParser.parse!(args, strict: [group: :string, data: :string])
    data = opts[:data] || "data"

    groups =
      case opts[:group] do
        nil -> data |> File.ls!() |> Enum.filter(&File.dir?(Path.join(data, &1))) |> Enum.sort()
        g -> [g]
      end

    errors = Enum.flat_map(groups, &Validator.validate_dir(Path.join(data, &1)))

    if errors == [] do
      Mix.shell().info("terms.validate: #{Enum.join(groups, ", ")} valid")
    else
      for e <- errors do
        loc = if e.line, do: "#{e.file}:#{e.line}", else: e.file
        Mix.shell().error("#{loc}: #{e.message}")
      end

      Mix.shell().error("terms.validate: #{length(errors)} problem(s)")
      exit({:shutdown, 1})
    end
  end
end
