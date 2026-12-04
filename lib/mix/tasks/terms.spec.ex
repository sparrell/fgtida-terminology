defmodule Mix.Tasks.Terms.Spec do
  @shortdoc "Generate the Technical Specification (the glossary) in spec-template layout"
  @moduledoc """
  Writes the TS for one group as a `spec-template` `src/doc` set: `index.rst` and
  `chapters/01_scope.rst` .. `chapters/05_bibliography.rst`. Only definitions at wg0 or fg
  are included; required terms with no approved definition read TBD.

      mix terms.spec [--group fgtida] [--format docx,pdf] [--out DIR] [--data data]

  `--format docx` / `pdf` add `ts.docx` / `ts.pdf`, built from the five chapters. The output
  directory defaults to the group's `output_path` plus `/ts`.
  """
  use Mix.Task

  alias FgtidaTerminology.Spec
  alias FgtidaTerminology.Report.Render
  alias FgtidaTerminology.Terms.YamlSafe

  @impl true
  def run(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [group: :string, format: :keep, out: :string, data: :string]
      )

    Mix.Task.run("app.config")
    group = opts[:group] || "fgtida"
    dir = Path.join(opts[:data] || "data", group)

    formats =
      opts
      |> Keyword.get_values(:format)
      |> Enum.flat_map(&String.split(&1, ",", trim: true))
      |> Enum.uniq()

    case Enum.reject(formats, &(&1 in ~w(rst docx pdf))) do
      [] -> :ok
      bad -> fail("unknown format #{Enum.join(bad, ", ")} (rst, docx, pdf)")
    end

    case Spec.build(dir) do
      {:ok, r} ->
        {:ok, cfg} = YamlSafe.load_file(Path.join(dir, "group.yaml"))
        out = opts[:out] || Path.join(cfg["output_path"] || Path.join("output", group), "ts")

        written =
          for {name, text} <- Enum.sort(r.files) do
            path = Path.join(out, name)
            File.mkdir_p!(Path.dirname(path))
            File.write!(path, text)
            path
          end

        chapters = for c <- Spec.chapters(), do: Path.join(out, "chapters/#{c}.rst")
        title = get_in(cfg, ["ts", "title"]) || "Technical Specification"

        extra =
          for f <- formats -- ["rst"] do
            path = Path.join(out, "ts.#{f}")

            ok!(
              if f == "docx",
                do: Render.docx(chapters, path, 1),
                else: Render.pdf(chapters, path, 1, title)
            )

            path
          end

        Mix.shell().info(
          "terms.spec: #{r.approved} approved definition(s) at #{Enum.join(r.statuses, ", ")}; " <>
            "TBD: #{list(r.tbd)}; several approved: #{list(r.several)}"
        )

        Enum.each(written ++ extra, &Mix.shell().info("  wrote #{&1}"))

      {:error, reason} ->
        fail(reason)
    end
  end

  defp list([]), do: "none"
  defp list(l), do: Enum.join(l, ", ")

  defp ok!(:ok), do: :ok
  defp ok!({:error, reason}), do: fail(reason)

  defp fail(reason) do
    Mix.shell().error("terms.spec: #{reason}")
    exit({:shutdown, 1})
  end
end
