defmodule Mix.Tasks.Release.Tag do
  @shortdoc "Tags a release whose committed SBOM was generated for it (ISC-10)"

  @moduledoc """
  Cuts the git tag `v<version>` for the version in `mix.exs`, and only on a
  commit that already holds the bill-of-materials files generated for that version.

  It refuses unless:

    * the working tree is clean,
    * `data/whatsnew.yaml` has a line for the version (ISC-319),
    * `mix bom` (which runs `mix sbom.cyclonedx`, the audits and the schema checks)
      leaves every file in `priv/static/bom/` byte for byte as committed, apart from
      the generation timestamps, and
    * the ISC-10 and ISC-113 tests pass (SBOM version and contents).

  It creates an annotated tag locally and never pushes; pushing the tag to the
  public repository is a separate, deliberate `git push origin v<version>`.

      mix release.tag
  """
  use Mix.Task

  @bom_dir "priv/static/bom"

  @impl true
  def run(_args) do
    version = Mix.Project.config()[:version]
    tag = "v" <> version

    if git!(["status", "--porcelain"]) != "", do: Mix.raise("working tree is not clean")
    if git!(["tag", "--list", tag]) != "", do: Mix.raise("tag #{tag} already exists")

    unless FgtidaTerminology.WhatsNew.listed?(version),
      do: Mix.raise("version #{version} has no line in data/whatsnew.yaml (ISC-319); not tagging")

    Mix.Task.run("bom")

    changed = for f <- bom_files(), not same_as_head?(f), do: f

    if changed != [] do
      git!(["checkout", "--" | changed])

      Mix.raise(
        "the committed BOM files are stale for #{version}: #{Enum.join(changed, ", ")}. " <>
          "Run `mix bom`, commit the result, then tag again."
      )
    end

    # mix bom rewrites timestamps; put the committed bytes back.
    git!(["checkout", "--", @bom_dir])

    {_, status} =
      System.cmd("mix", ["test", "--only", "isc:10", "--only", "isc:113"],
        env: [{"MIX_ENV", "test"}],
        into: IO.stream()
      )

    if status != 0, do: Mix.raise("ISC-10 / ISC-113 tests failed; not tagging")

    git!(["tag", "-a", tag, "-m", "FG-TIDA Terminology #{tag} (SBOM: #{@bom_dir}/sbom.cdx.json)"])
    Mix.shell().info("Tagged #{tag} locally. Push it with: git push origin #{tag}")
  end

  defp bom_files, do: Path.wildcard(Path.join(@bom_dir, "*.json"))

  # The generator stamps the run time into each file; compare everything else.
  defp same_as_head?(path) do
    strip(File.read!(path)) == strip(git!(["show", "HEAD:" <> path], trim: false))
  end

  defp strip(json) do
    json
    |> Jason.decode!()
    |> drop_times()
  end

  defp drop_times(%{} = m),
    do:
      m
      |> Map.drop(~w(timestamp created serialNumber))
      |> Map.new(fn {k, v} -> {k, drop_times(v)} end)

  defp drop_times(l) when is_list(l), do: Enum.map(l, &drop_times/1)
  defp drop_times(v), do: v

  defp git!(args, opts \\ []) do
    case System.cmd("git", args, stderr_to_stdout: true) do
      {out, 0} -> if Keyword.get(opts, :trim, true), do: String.trim(out), else: out
      {out, _} -> Mix.raise("git #{Enum.join(args, " ")} failed: #{out}")
    end
  end
end
