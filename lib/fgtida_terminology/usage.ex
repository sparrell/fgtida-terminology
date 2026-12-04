defmodule FgtidaTerminology.Usage do
  @moduledoc """
  Which terms each work product uses, at document level.

  `data/<group>/work_products.yaml` names each work product once, with where its current
  baseline lives: a GitHub `repo` (owner/name, optional `path`) or a local `file`
  (.md, .rst or .txt, relative to the project root). Only the most recent baseline or
  current text of a work product belongs there, never older versions or contributions.

  `run/2` reads every baseline, finds the defined terms in it by the same rules the site
  uses to link terms (whole word, any case, plurals, the hyphen rule, abbreviations) and
  writes `data/<group>/usage.yaml`: per work product, what it read and the sorted slugs.
  No page, clause or line is recorded. If any work product cannot be read, nothing is
  written.

  git is always run with an argument list, never a shell string, and only against
  `https://github.com/<owner>/<name>.git` for an owner/name that passed `check/1`.
  """

  alias FgtidaTerminology.Catalog
  alias FgtidaTerminology.Terms.{Store, YamlEmit}

  @name ~r/\A[A-Za-z0-9][A-Za-z0-9._-]*\z/
  @text_ext ~w(.md .rst .txt)

  # ---------- checks shared by the validator and run/2

  @doc "Problems with a work products list, as plain messages."
  def check(wps) when is_list(wps) do
    shape =
      wps
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {wp, i} -> check_one(wp, i) end)

    dups =
      for {id, n} <- Enum.frequencies(for(wp <- wps, is_map(wp), do: wp["id"])),
          is_binary(id),
          n > 1,
          do: "work product id #{inspect(id)} is used #{n} times"

    shape ++ dups
  end

  def check(nil), do: []
  def check(_), do: ["work_products.yaml must be a list"]

  defp check_one(wp, i) when is_map(wp) do
    label = "work product #{i} (#{inspect(wp["id"])})"
    repo = wp["repo"]
    file = wp["file"]

    [
      unless(str?(wp["id"]) and Regex.match?(@name, wp["id"]),
        do: "#{label}: id must be letters, digits, '.', '_' or '-'"
      ),
      unless(str?(wp["title"]), do: "#{label}: title is required"),
      cond do
        str?(repo) and str?(file) ->
          "#{label}: give repo or file, not both"

        not str?(repo) and not str?(file) ->
          "#{label}: give a repo or a file"

        str?(repo) and not repo?(repo) ->
          "#{label}: repo must be owner/name on GitHub"

        str?(file) and Path.extname(file) not in @text_ext ->
          "#{label}: file must be .md, .rst or .txt"

        true ->
          nil
      end,
      if(wp["path"] != nil and not safe_rel?(wp["path"]),
        do: "#{label}: path must be relative and stay inside the repo"
      )
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp check_one(_, i), do: ["work product #{i}: must be a map"]

  defp repo?(r) do
    case String.split(r, "/") do
      [o, n] -> Regex.match?(@name, o) and Regex.match?(@name, n)
      _ -> false
    end
  end

  defp safe_rel?(p) when is_binary(p),
    do: Path.type(p) == :relative and ".." not in Path.split(p)

  defp safe_rel?(_), do: false

  @doc "Problems with usage.yaml against the work products and term slugs."
  def check_usage(usage, wps, slugs) do
    ids = MapSet.new(for wp <- List.wrap(wps), is_map(wp), do: wp["id"])

    for u <- list(is_map(usage) && usage["work_products"]), reduce: [] do
      acc ->
        cond do
          not is_map(u) ->
            acc ++ ["usage entry must be a map"]

          u["id"] not in ids ->
            acc ++
              ["usage names work product #{inspect(u["id"])}, which is not in work_products.yaml"]

          true ->
            acc ++
              for s <- list(u["terms"]),
                  not MapSet.member?(slugs, s),
                  do: "usage of #{u["id"]} names #{inspect(s)}, which is not a term"
        end
    end
  end

  # ---------- scanning

  @doc "Sorted slugs of the defined terms mentioned in `text`."
  def scan(%Catalog{link_regex: nil}, _text), do: []

  def scan(%Catalog{link_regex: re, link_targets: targets}, text) do
    Regex.scan(re, text)
    |> Enum.flat_map(fn [m | _] ->
      case Catalog.target_for(targets, m) do
        %{slug: s} -> [s]
        _ -> []
      end
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  # ---------- run

  @doc """
  Scan every work product of the group in `dir` and write `usage.yaml`.

  Options: `:git` (a function taking an argument list, returning `{output, status}`),
  `:root` (where `file` paths are resolved, default the current directory) and `:cache`
  (where repos are cloned, default `tmp/work-products`).
  """
  def run(dir, opts \\ []) do
    {data, load_errs} = Store.load(dir)
    git = Keyword.get(opts, :git, &git/1)
    root = Keyword.get(opts, :root, File.cwd!())
    cache = Keyword.get(opts, :cache, Path.join(File.cwd!(), "tmp/work-products"))

    case load_errs ++ Enum.map(check(data.work_products), &%{message: &1}) do
      [] ->
        c = Catalog.build(dir)

        results =
          Enum.map(data.work_products, fn wp ->
            case read(wp, git, root, cache) do
              {:ok, read, text} -> {:ok, wp["id"], read, scan(c, text)}
              {:error, why} -> {:error, "#{wp["id"]}: #{why}"}
            end
          end)

        case for({:error, m} <- results, do: m) do
          [] ->
            doc = [
              {"work_products",
               for(
                 {:ok, id, read, slugs} <- results,
                 do: [{"id", id}, {"read", read}, {"terms", slugs}]
               )}
            ]

            out = Path.join(dir, "usage.yaml")
            tmp = out <> ".tmp"
            File.write!(tmp, YamlEmit.encode(doc))
            File.rename!(tmp, out)
            {:ok, out}

          errs ->
            {:error, errs}
        end

      errs ->
        {:error, Enum.map(errs, & &1.message)}
    end
  end

  defp read(%{"repo" => repo} = wp, git, _root, cache) when is_binary(repo) do
    dest = Path.join(cache, wp["id"])
    File.rm_rf!(dest)
    File.mkdir_p!(Path.dirname(dest))
    url = "https://github.com/#{repo}.git"

    with {_, 0} <- git.(["clone", "--depth", "1", "--quiet", url, dest]),
         {sha, 0} <- git.(["-C", dest, "rev-parse", "HEAD"]) do
      sub = wp["path"]
      base = if sub, do: Path.join(dest, sub), else: dest

      text =
        Path.wildcard(Path.join(base, "**/*"))
        |> Enum.filter(&(Path.extname(&1) in @text_ext and File.regular?(&1)))
        |> Enum.sort()
        |> Enum.map_join("\n\n", &File.read!/1)

      read = "#{repo}@#{String.trim(sha)}" <> if(sub, do: " #{sub}", else: "")
      {:ok, read, text}
    else
      {out, status} -> {:error, "git failed (#{status}) for #{url}: #{String.trim(out)}"}
    end
  end

  defp read(%{"file" => file}, _git, root, _cache) do
    case File.read(Path.expand(file, root)) do
      {:ok, text} -> {:ok, file, text}
      {:error, r} -> {:error, "cannot read #{file}: #{:file.format_error(r)}"}
    end
  end

  defp git(args), do: System.cmd("git", args, stderr_to_stdout: true)

  defp str?(s), do: is_binary(s) and String.trim(s) != ""
  defp list(l) when is_list(l), do: l
  defp list(_), do: []
end
