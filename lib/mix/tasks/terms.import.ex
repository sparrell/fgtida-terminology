defmodule Mix.Tasks.Terms.Import do
  @shortdoc "Import term data from submitted RST contributions"
  @moduledoc """
      mix terms.import --from <contributions dir> [--group fgtida] [--data data] [--import import/<group>] [--force] [--allow-unparsed]

  Reads `SUBMITTED.md` in the given directory and every listed package that has a
  definitions chapter. Prints counts, merges, bibliography conflicts, and every line it
  could not parse or key. Exits non-zero when any line is unparsed or unkeyed, unless
  `--allow-unparsed` is given.

  Writes only when `data/<group>/terms` is empty, or with `--force` (which replaces the
  imported files; use it to re-seed, never after the group has edited the data).
  """
  use Mix.Task

  alias FgtidaTerminology.Terms.Importer

  @impl true
  def run(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          from: :string,
          group: :string,
          data: :string,
          import: :string,
          force: :boolean,
          allow_unparsed: :boolean
        ]
      )

    from = opts[:from] || Mix.raise("--from <contributions dir> is required")
    group = opts[:group] || "fgtida"
    data_dir = Path.join(opts[:data] || "data", group)
    plan = Importer.plan(from, import_dir: opts[:import] || Path.join("import", group))
    r = plan.report

    for {doc, n} <- Enum.sort(r.counts), do: Mix.shell().info("#{doc}: #{n} entries")

    Mix.shell().info(
      "terms: #{map_size(plan.terms)}, bibliography: #{map_size(plan.bibliography)}"
    )

    for m <- r.merged,
        do: Mix.shell().info("merged identical entry in #{m.term}: #{Enum.join(m.docs, " + ")}")

    for c <- r.conflicts,
        do:
          Mix.shell().info(
            "bibliography #{c.key}: kept #{inspect(c.kept)}; other wording #{inspect(c.other)}"
          )

    for m <- r.missing_refs,
        do:
          Mix.shell().info(
            "citation missing: [#{m.key}] is cited in #{Enum.join(m.docs, ", ")} but in no bibliography; imported as missing: true"
          )

    for u <- r.unparsed, do: Mix.shell().error("unparsed #{u.doc} line #{u.line}: #{u.text}")

    for u <- r.unkeyed,
        do: Mix.shell().error("unkeyed #{u.doc} line #{u.line}: [#{u.source}] (#{u.why})")

    problems = length(r.unparsed) + length(r.unkeyed)
    existing = Path.wildcard(Path.join(data_dir, "terms/*.yaml"))

    cond do
      problems > 0 and !opts[:allow_unparsed] ->
        Mix.shell().error("terms.import: #{problems} line(s) not imported; nothing written")
        exit({:shutdown, 1})

      existing != [] and !opts[:force] ->
        Mix.shell().error(
          "terms.import: #{data_dir}/terms already holds data; pass --force to replace it"
        )

        exit({:shutdown, 1})

      true ->
        if opts[:force], do: Enum.each(existing, &File.rm!/1)
        Importer.write(plan, data_dir)
        Mix.shell().info("terms.import: wrote #{data_dir}")
    end
  end
end
