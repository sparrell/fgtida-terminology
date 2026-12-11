defmodule FgtidaTerminology.Proposals do
  @moduledoc """
  Site proposals (ISA F13). A signed-in editor's definition becomes one new `contributed`
  entry, attributed from the editor list, and arrives as a pull request on GitHub. Merging
  that pull request is the maintainer's approval; `approve_merged/2` records it in the data.

  GitHub is reached in one of two ways, chosen by the `:github_backend` app setting:

    * `:gh` (development and tests): the `gh` CLI, called with argument lists (never a
      shell), with user text passed with `-f` (a raw string), never `-F` (which reads
      `@file`). The runner is the `:gh_runner` app setting (a 1-arity function of the
      argument list returning `{output, exit_status}`), so tests use a fake.
    * `:app` (production): the site's GitHub App over HTTPS (`GitHubApp`, ISC-212). With
      the app's secrets not set, proposals are refused with a plain message (ISC-214).
  """

  alias FgtidaTerminology.GitHubApp
  alias FgtidaTerminology.Terms.{Importer, Store, TermYaml, YamlSafe}

  @off "Proposing on this site is not switched on yet. Propose on GitHub for now."

  # Which way to GitHub: a test's own runner wins, then the app setting.
  defp backend(opts) do
    cond do
      opts[:gh] -> :gh
      Application.get_env(:fgtida_terminology, :github_backend, :gh) != :app -> :gh
      GitHubApp.configured?() -> :app
      true -> :off
    end
  end

  @max_text 5000
  @max_term 200
  @max_clause 40
  @max_note 2000
  @max_abbreviation 40
  @label "site-proposal"
  @marker "site-proposal-entries:"

  def label, do: @label

  def repo, do: Application.get_env(:fgtida_terminology, :proposal_repo)

  # ---------- building the change

  @doc "The term slug and file path a proposal for this term name lands in."
  def target(catalog, name) do
    name = clean(name)
    down = String.downcase(name)

    slug =
      case Enum.find(catalog.terms, &(String.downcase(&1.term) == down)) do
        nil -> Store.slugify(name)
        t -> t.slug
      end

    {slug, "data/#{Path.basename(catalog.dir)}/terms/#{slug}.yaml"}
  end

  @doc """
  Build the new file content. `current` is the term file as it is on `main` (nil for a new
  term). Returns `{:ok, %{slug, path, entry_id, term, content}}` or `{:error, [reason]}`.
  """
  def build(params, editor, catalog, current, %Date{} = today, opts \\ []) do
    name = clean(params["term"])
    text = params["text"] |> to_string() |> String.replace("\r\n", "\n") |> String.trim()
    source = clean(params["source"])
    clause = clean(params["clause"])
    abbreviation = params["abbreviation"] |> to_string() |> String.trim()
    note = params["note"] |> to_string() |> String.replace("\r\n", "\n") |> String.trim()
    {slug, path} = target(catalog, name)

    base =
      case current && YamlSafe.load_string(current) do
        {:ok, %{} = t} -> t
        _ -> %{"term" => name, "slug" => slug, "entries" => []}
      end

    errors =
      [
        if(not String.match?(name, ~r/\p{L}/u),
          do: "The term needs at least one letter."
        ),
        if(String.length(name) > @max_term,
          do: "The term is over #{@max_term} characters."
        ),
        if(text == "", do: "The definition is empty."),
        if(String.length(text) > @max_text,
          do: "The definition is over #{@max_text} characters."
        ),
        if(source != "new" and not Map.has_key?(catalog.bib, source),
          do: "The source must be new or a key from the bibliography."
        ),
        if(String.length(clause) > @max_clause,
          do: "The clause is over #{@max_clause} characters."
        ),
        if(String.length(note) > @max_note, do: "The note is over #{@max_note} characters."),
        if(String.length(abbreviation) > @max_abbreviation,
          do: "The abbreviation is over #{@max_abbreviation} characters."
        ),
        if(String.contains?(abbreviation, ["\n", "\r"]),
          do: "The abbreviation must be one line."
        ),
        if(abbreviation != "" and base["abbreviation"] not in [nil, "", abbreviation],
          do:
            "This term already has the abbreviation #{base["abbreviation"]}; to change it, say so in the note."
        ),
        if(Enum.any?(base["entries"] || [], &(&1["text"] == text)),
          do: "That definition is already on this term."
        )
      ] ++
        for k <- Importer.inline_refs([text, note]),
            not Map.has_key?(catalog.bib, k),
            do: "The text cites [#{k}], which is not in the bibliography."

    case Enum.reject(errors, &is_nil/1) do
      [] ->
        date = Date.to_iso8601(today)
        seq = opts[:seq] || rem(System.os_time(:millisecond), 86_400_000)
        id = "#{slug}-site-#{Calendar.strftime(today, "%Y%m%d")}-#{seq}"

        entry =
          %{
            "id" => id,
            "kind" => "definition",
            "text" => text,
            "origin" => source,
            "status" => "contributed",
            "attributions" => [
              %{
                "contributor" => editor.name,
                "organization" => editor.organization,
                "date" => date,
                "contribution" => "site proposal"
              }
            ],
            "status_history" => [
              %{"status" => "contributed", "date" => date, "by" => "site proposal"}
            ]
          }
          |> put_if("clause", clause)
          |> put_if("editor_notes", note != "" && [note])

        term =
          base
          |> Map.update("entries", [entry], &(&1 ++ [entry]))
          |> put_if("abbreviation", abbreviation)

        {:ok,
         %{
           slug: slug,
           path: path,
           entry_id: id,
           term: term["term"],
           abbreviation: if(abbreviation != "", do: abbreviation),
           text: text,
           source: source,
           clause: clause,
           note: note,
           content: TermYaml.encode(term)
         }}

      errs ->
        {:error, errs}
    end
  end

  defp put_if(m, _k, v) when v in [nil, false, ""], do: m
  defp put_if(m, k, v), do: Map.put(m, k, v)

  defp clean(v), do: v |> to_string() |> String.trim()

  # ---------- GitHub

  @doc "The term file as it is on `main`: `{:ok, text, sha}`, `{:ok, nil, nil}` if absent."
  def fetch_main(path, opts \\ []) do
    case backend(opts) do
      :gh -> gh_fetch_main(path, opts)
      :app -> app_fetch_main(path)
      :off -> {:error, @off}
    end
  end

  defp app_fetch_main(path) do
    with {:ok, token} <- GitHubApp.token(repo()) do
      url = "/repos/#{repo()}/contents/#{URI.encode(path)}?ref=main"

      case GitHubApp.request(:get, url, nil, token) do
        {:ok, 200, %{"content" => b64, "sha" => sha}} ->
          case Base.decode64(String.replace(b64, "\n", "")) do
            {:ok, text} -> {:ok, text, sha}
            :error -> {:error, "GitHub returned an unreadable file."}
          end

        {:ok, 404, _} ->
          {:ok, nil, nil}

        _ ->
          {:error, "GitHub could not be reached. Try again in a minute."}
      end
    end
  end

  defp gh_fetch_main(path, opts) do
    case gh(["api", "repos/#{repo()}/contents/#{path}?ref=main"], opts) do
      {out, 0} ->
        with {:ok, %{"content" => b64, "sha" => sha}} <- JSON.decode(out),
             {:ok, text} <- Base.decode64(String.replace(b64, "\n", "")) do
          {:ok, text, sha}
        else
          _ -> {:error, "GitHub returned an unreadable file."}
        end

      {_, _} ->
        {:ok, nil, nil}
    end
  end

  @doc "Open the pull request for a built proposal. Returns `{:ok, url}` or `{:error, reason}`."
  def open_pr(p, editor, file_sha, opts \\ []) do
    r = repo()
    branch = "site-proposal/#{p.entry_id}"

    # The marker comes first, before any text a proposer typed, so a term name carrying
    # its own marker cannot change which entries a merge approves (ISC-183).
    body = """
    <!-- #{@marker} #{p.entry_id} -->

    Proposed on the FG-TIDA Terminology site.

    - Term: #{p.term}#{abbreviation_line(p)}
    - Contributor: #{editor.name} (#{editor.organization})
    - New entry: `#{p.entry_id}` (status contributed)
    - Source: #{source_line(p)}#{note_line(p)}

    Definition:

    #{quote_text(p)}

    Merging this pull request makes the entry maintainer-approved; then run
    `mix terms.approve_merged` to record it in the data.
    """

    case backend(opts) do
      :gh -> gh_open_pr(r, branch, body, p, editor, file_sha, opts)
      :app -> app_open_pr(r, branch, body, p, editor, file_sha)
      :off -> {:error, @off}
    end
  end

  defp abbreviation_line(%{abbreviation: a}) when is_binary(a), do: "\n- Abbreviation: #{a}"
  defp abbreviation_line(_), do: ""

  # ISC-314: the reviewer reads the definition in the pull request itself.
  defp source_line(%{source: "new"}), do: "[new]"

  defp source_line(%{source: s, clause: c}) when is_binary(s) and c not in [nil, ""],
    do: "[#{s}, #{c}]"

  defp source_line(%{source: s}) when is_binary(s), do: "[#{s}]"
  defp source_line(_), do: "(not recorded)"

  defp note_line(%{note: n}) when is_binary(n) and n != "",
    do: "\n- Note: " <> String.replace(n, ~r/\s*\n\s*/, " ")

  defp note_line(_), do: ""

  defp quote_text(%{text: t}) when is_binary(t),
    do: t |> String.split("\n") |> Enum.map_join("\n", &String.trim_trailing("> " <> &1))

  defp quote_text(_), do: "(not recorded)"

  # The same pull request as the `gh` route makes, through the GitHub App (ISC-217).
  defp app_open_pr(r, branch, body, p, editor, file_sha) do
    with {:ok, token} <- GitHubApp.token(r),
         call = fn method, path, json ->
           GitHubApp.request(method, "/repos/#{r}" <> path, json, token)
         end,
         {:ok, %{"object" => %{"sha" => base}}} <- ok(call.(:get, "/git/ref/heads/main", nil)),
         {:ok, _} <-
           ok(call.(:post, "/git/refs", %{ref: "refs/heads/#{branch}", sha: base})) do
      # From here on a failure leaves a branch behind, so it is deleted (ISC-192).
      case app_finish_pr(call, branch, body, p, editor, file_sha) do
        {:ok, _} = ok ->
          ok

        error ->
          call.(:delete, "/git/refs/heads/#{branch}", nil)
          error
      end
    end
  end

  defp app_finish_pr(call, branch, body, p, editor, file_sha) do
    file =
      %{
        message: "Propose #{p.entry_id} (#{editor.name}, site proposal)",
        content: Base.encode64(p.content),
        branch: branch
      }
      |> put_if(:sha, file_sha)

    label = %{name: @label, color: "0E8A16", description: "Proposed on the terminology site"}
    pull = %{title: "Propose a definition of #{p.term}", head: branch, base: "main", body: body}

    with {:ok, _} <- ok(call.(:put, "/contents/#{URI.encode(p.path)}", file)),
         # The label may exist already; GitHub then answers 422, which is fine.
         _ <- call.(:post, "/labels", label),
         {:ok, %{"html_url" => url, "number" => number}} <- ok(call.(:post, "/pulls", pull)),
         {:ok, _} <- ok(call.(:post, "/issues/#{number}/labels", %{labels: [@label]})) do
      {:ok, url}
    end
  end

  # A 2xx answer is success; anything else is an error an editor can read. GitHub's own
  # short message is shown, never a credential (ISC-215).
  defp ok({:ok, status, body}) when status in 200..299, do: {:ok, body || %{}}

  defp ok({:ok, status, body}) do
    why = if is_map(body), do: body["message"] |> to_string() |> String.slice(0, 200), else: ""
    {:error, "GitHub refused the change (#{status}): " <> why}
  end

  defp ok({:error, _}), do: {:error, "GitHub could not be reached. Try again in a minute."}

  defp gh_open_pr(r, branch, body, p, editor, file_sha, opts) do
    put =
      [
        "api",
        "-X",
        "PUT",
        "repos/#{r}/contents/#{p.path}",
        "-f",
        "message=Propose #{p.entry_id} (#{editor.name}, site proposal)",
        "-f",
        "content=#{Base.encode64(p.content)}",
        "-f",
        "branch=#{branch}"
      ] ++ if(file_sha, do: ["-f", "sha=#{file_sha}"], else: [])

    with {:ok, base} <-
           step(["api", "repos/#{r}/git/ref/heads/main", "--jq", ".object.sha"], opts),
         {:ok, _} <-
           step(
             [
               "api",
               "-X",
               "POST",
               "repos/#{r}/git/refs",
               "-f",
               "ref=refs/heads/#{branch}",
               "-f",
               "sha=#{String.trim(base)}"
             ],
             opts
           ) do
      # From here on a failure leaves a branch behind, so it is deleted (ISC-192).
      case finish_pr(r, branch, put, body, p, opts) do
        {:ok, _} = ok ->
          ok

        error ->
          gh(["api", "-X", "DELETE", "repos/#{r}/git/refs/heads/#{branch}"], opts)
          error
      end
    end
  end

  defp finish_pr(r, branch, put, body, p, opts) do
    with {:ok, _} <- step(put, opts),
         _ <-
           gh(
             ["label", "create", @label, "--repo", r, "--color", "0E8A16", "--force"] ++
               ["--description", "Proposed on the terminology site"],
             opts
           ),
         {:ok, url} <-
           step(
             [
               "pr",
               "create",
               "--repo",
               r,
               "--base",
               "main",
               "--head",
               branch,
               "--title",
               "Propose a definition of #{p.term}",
               "--body",
               body,
               "--label",
               @label
             ],
             opts
           ) do
      {:ok, url |> String.trim() |> String.split("\n") |> List.last()}
    end
  end

  defp step(args, opts) do
    case gh(args, opts) do
      {out, 0} -> {:ok, out}
      {out, _} -> {:error, "GitHub refused the change: " <> String.slice(out, 0, 300)}
    end
  end

  defp gh(args, opts) do
    runner = opts[:gh] || Application.get_env(:fgtida_terminology, :gh_runner, &default_gh/1)
    runner.(args)
  end

  defp default_gh(args), do: System.cmd("gh", args, stderr_to_stdout: true)

  # ---------- approval on merge

  @doc """
  Record maintainer approval for every entry listed in a merged `site-proposal` pull request.
  Only entries still `contributed` change; each gets a status-history line dated the merge
  day naming the pull request. Returns `{:ok, [{entry_id, pr_number}]}` for what changed.
  """
  def approve_merged(dir, opts \\ []) do
    args =
      ["pr", "list", "--repo", repo() || "", "--state", "merged", "--label", @label] ++
        ["--limit", "500", "--json", "number,mergedAt,body,files"]

    with {:ok, out} <- step(args, opts),
         {:ok, prs} when is_list(prs) <- JSON.decode(out) do
      wanted =
        for %{"number" => n, "mergedAt" => m, "body" => b} = pr <- prs,
            is_binary(m),
            id <- entry_ids(b),
            into: %{},
            do: {id, {n, String.slice(m, 0, 10), changed_terms(pr)}}

      changed =
        for path <- Path.wildcard(Path.join(dir, "terms/*.yaml")) |> Enum.sort(),
            {:ok, t} = YamlSafe.load_file(path),
            {t2, hits} = approve_term(t, "terms/" <> Path.basename(path), wanted),
            hits != [] do
          File.write!(path <> ".tmp", TermYaml.encode(t2))
          File.rename!(path <> ".tmp", path)
          hits
        end

      {:ok, List.flatten(changed)}
    else
      {:ok, _} -> {:error, "GitHub returned an unexpected pull request list."}
      other -> other
    end
  end

  @doc "Entry ids named in a pull request body's marker line."
  def entry_ids(body) when is_binary(body) do
    case Regex.run(~r/#{@marker}\s*([^>]*?)\s*-->/, body) do
      [_, ids] -> ids |> String.split(~r/[\s,]+/, trim: true)
      _ -> []
    end
  end

  def entry_ids(_), do: []

  # The term files a pull request changed, as "terms/<slug>.yaml". An entry is approved
  # only from a pull request that changed its own term file (ISC-183).
  defp changed_terms(pr) do
    for %{"path" => p} <- pr["files"] || [],
        [_, rel] <- [Regex.run(~r{(terms/[^/]+\.yaml)$}, p)],
        into: MapSet.new(),
        do: rel
  end

  defp approve_term(t, rel, wanted) do
    {entries, hits} =
      Enum.map_reduce(t["entries"] || [], [], fn e, acc ->
        case wanted[e["id"]] do
          {n, date, files} when is_map_key(e, "status") ->
            if e["status"] == "contributed" and MapSet.member?(files, rel) do
              h = %{
                "status" => "maintainer-approved",
                "date" => date,
                "by" => "pull request ##{n}"
              }

              {%{
                 e
                 | "status" => "maintainer-approved",
                   "status_history" => (e["status_history"] || []) ++ [h]
               }, [{e["id"], n} | acc]}
            else
              {e, acc}
            end

          _ ->
            {e, acc}
        end
      end)

    {%{t | "entries" => entries}, Enum.reverse(hits)}
  end
end
