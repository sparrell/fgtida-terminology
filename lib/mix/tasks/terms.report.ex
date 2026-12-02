defmodule Mix.Tasks.Terms.Report do
  @shortdoc "Generate the terms clause and bibliography of the Technical Report"
  @moduledoc """
  Writes the terms clause and bibliography for one group, in ITU Technical Report style.

      mix terms.report [--group fgtida] [--status fg[,wg0]] [--format rst|docx|pdf]...
                       [--clause 3] [--out DIR] [--data data]

  The RST chapters (`02_definitions.rst`, `07_references.rst`) are always written; they drop
  into an FG-TIDA `spec-template` repo. `--format docx` and `--format pdf` add
  `terms-clause.docx` and `terms-clause.pdf`. `--format` may be repeated or comma-separated.

  `--status` defaults to the top of the group's ladder. Only `definition` entries at the given
  statuses are reported; hidden statuses are refused. The output directory defaults to the
  group's `output_path`. Exits non-zero when nothing matches or a tool fails.
  """
  use Mix.Task

  alias FgtidaTerminology.Report
  alias FgtidaTerminology.Report.Render
  alias FgtidaTerminology.Terms.YamlSafe

  @impl true
  def run(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          group: :string,
          status: :string,
          format: :keep,
          clause: :integer,
          out: :string,
          data: :string
        ]
      )

    group = opts[:group] || "fgtida"
    dir = Path.join(opts[:data] || "data", group)
    clause = opts[:clause] || 3

    statuses =
      case opts[:status] do
        nil -> nil
        s -> s |> String.split(",", trim: true) |> Enum.map(&String.trim/1)
      end

    formats =
      opts
      |> Keyword.get_values(:format)
      |> Enum.flat_map(&String.split(&1, ",", trim: true))
      |> Enum.uniq()

    case Enum.reject(formats, &(&1 in ~w(rst docx pdf))) do
      [] -> :ok
      bad -> fail("unknown format #{Enum.join(bad, ", ")} (rst, docx, pdf)")
    end

    with {:ok, r} <- Report.build(dir, statuses: statuses, clause: clause) do
      {:ok, group_cfg} = YamlSafe.load_file(Path.join(dir, "group.yaml"))
      out = opts[:out] || group_cfg["output_path"] || Path.join("output", group)
      File.mkdir_p!(out)

      {dfile, rfile} = Report.files()
      defs = Path.join(out, dfile)
      refs = Path.join(out, rfile)
      File.write!(defs, r.definitions)
      File.write!(refs, r.references)
      written = [defs, refs]

      title = "#{group_cfg["name"] || group} terms clause"

      written =
        Enum.reduce(formats -- ["rst"], written, fn
          "docx", acc ->
            path = Path.join(out, "terms-clause.docx")
            ok!(Render.docx([defs, refs], path, clause))
            acc ++ [path]

          "pdf", acc ->
            path = Path.join(out, "terms-clause.pdf")
            ok!(Render.pdf([defs, refs], path, clause, title))
            acc ++ [path]
        end)

      Mix.shell().info(
        "terms.report: #{r.count} definition(s) at #{Enum.join(r.statuses, ", ")}, " <>
          "#{length(r.keys)} bibliography entr#{if length(r.keys) == 1, do: "y", else: "ies"}"
      )

      Enum.each(written, &Mix.shell().info("  wrote #{&1}"))

      for {key, ids} <- r.missing do
        Mix.shell().error(
          "terms.report: [#{key}] printed as \"citation missing\" (cited by #{Enum.join(ids, ", ")})"
        )
      end
    else
      {:error, reason} -> fail(reason)
    end
  end

  defp ok!(:ok), do: :ok
  defp ok!({:error, reason}), do: fail(reason)

  defp fail(reason) do
    Mix.shell().error("terms.report: #{reason}")
    exit({:shutdown, 1})
  end
end
