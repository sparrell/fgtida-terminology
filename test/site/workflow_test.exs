defmodule FgtidaTerminology.WorkflowTest do
  @moduledoc """
  The deploy workflow (phase 5 step 7, ISC-224..229). The repository is public, so the
  workflow file is checked as text and as data: what starts it, what it may touch, and
  where the Fly token is visible.
  """
  use ExUnit.Case, async: true

  @path ".github/workflows/deploy.yml"

  defp text, do: File.read!(@path)
  defp wf, do: YamlElixir.read_from_string!(text())

  # YAML 1.1 reads a bare `on` key as the boolean true.
  defp triggers(wf), do: wf["on"] || wf[true]

  @tag isc: 224
  test "ISC-224 the workflow runs on a push to main and on nothing else" do
    on = triggers(wf())
    assert is_map(on), "`on` must be a map naming its one trigger"
    assert Map.keys(on) == ["push"]
    assert on["push"] == %{"branches" => ["main"]}

    for banned <- ~w(pull_request pull_request_target workflow_run schedule issue_comment
                     workflow_dispatch workflow_call) do
      refute text() =~ ~r/^\s*#{banned}\s*:/m, "#{banned} must not start the deploy"
    end
  end

  @tag isc: 225
  test "ISC-225 every action is pinned to a full commit" do
    uses = Regex.scan(~r/^\s*(?:-\s*)?uses:\s*(\S+)/m, text(), capture: :all_but_first)
    uses = List.flatten(uses)
    assert length(uses) >= 3

    for u <- uses do
      assert u =~ ~r/^[\w.-]+\/[\w.\/-]+@[0-9a-f]{40}$/, "#{u} is not pinned to a commit"
    end
  end

  @tag isc: 226
  test "ISC-226 contents read only, and the Fly token is in the deploy job only" do
    wf = wf()
    assert wf["permissions"] == %{"contents" => "read"}

    for {name, job} <- wf["jobs"] do
      refute Map.has_key?(job, "permissions"), "job #{name} widens the permissions"
    end

    assert inspect(wf["jobs"]["deploy"]) =~ "secrets.FLY_API_TOKEN"
    refute inspect(wf["jobs"]["test"]) =~ "secrets."
    refute inspect(Map.drop(wf, ["jobs"])) =~ "secrets."

    # Exactly one place reads a secret, and it is the Fly token.
    assert Regex.scan(~r/secrets\.(\w+)/, text(), capture: :all_but_first) == [
             ["FLY_API_TOKEN"]
           ]
  end

  @tag isc: 227
  test "ISC-227 deploy needs the test job, which scans and tests on the image's versions" do
    wf = wf()
    assert Map.keys(wf["jobs"]) |> Enum.sort() == ["deploy", "test"]
    assert wf["jobs"]["deploy"]["needs"] in ["test", ["test"]]
    refute Map.has_key?(wf["jobs"]["deploy"], "if")

    runs =
      for step <- wf["jobs"]["test"]["steps"], r = step["run"], do: r

    refute Enum.any?(wf["jobs"]["test"]["steps"], &(&1["continue-on-error"] == true))
    assert Enum.any?(runs, &(&1 =~ "bun scripts/scan-history.ts"))
    assert Enum.any?(runs, &(&1 =~ ~r/^mix test\s*$/m))

    # pandoc, which two report tests call, is a named version checked before install.
    pandoc = Enum.find(runs, &(&1 =~ "pandoc"))
    assert pandoc, "the test job must install pandoc"
    assert pandoc =~ ~r/releases\/download\/\$\{?PANDOC_VERSION\}?\//
    assert pandoc =~ ~r/sha256sum (-c|--check)/
    assert pandoc =~ ~r/set -euo pipefail/
    env = Enum.find(wf["jobs"]["test"]["steps"], &((&1["run"] || "") =~ "pandoc"))["env"]
    assert env["PANDOC_VERSION"] =~ ~r/^\d+\.\d+(\.\d+)*$/
    assert env["PANDOC_SHA256"] =~ ~r/^[0-9a-f]{64}$/
    idx = fn re -> Enum.find_index(runs, &(&1 =~ re)) end
    assert idx.(~r/pandoc/) < idx.(~r/^mix test\s*$/m)

    # The same Elixir and Erlang as the production image.
    docker = File.read!("Dockerfile")
    [_, elixir] = Regex.run(~r/ARG ELIXIR_VERSION=(\S+)/, docker)
    [_, otp] = Regex.run(~r/ARG OTP_VERSION=(\S+)/, docker)
    beam = Enum.find(wf["jobs"]["test"]["steps"], &((&1["uses"] || "") =~ "setup-beam"))
    assert to_string(beam["with"]["elixir-version"]) == elixir
    assert to_string(beam["with"]["otp-version"]) == otp
    assert beam["with"]["version-type"] == "strict"

    # The scan reads every commit, so the checkout fetches all of them.
    co = Enum.find(wf["jobs"]["test"]["steps"], &((&1["uses"] || "") =~ "actions/checkout"))
    assert co["with"]["fetch-depth"] == 0
    assert co["with"]["persist-credentials"] == false
  end

  @tag isc: 228
  test "ISC-228 one deploy at a time, never cancelled part-way" do
    c = wf()["concurrency"]
    assert is_binary(c["group"]) and c["group"] != ""
    refute c["group"] =~ "${{", "the group is one fixed name, so every run shares it"
    assert c["cancel-in-progress"] == false
  end

  @tag isc: 229
  test "ISC-229 the deploy guide and the threat model describe the workflow and its token" do
    doc = File.read!("docs/deploy.md")
    assert doc =~ ".github/workflows/deploy.yml"
    assert doc =~ "`FLY_API_TOKEN`"
    assert doc =~ "fly tokens create deploy"
    assert doc =~ ~r/sign(s|ed) every editor out|ends every session/

    tm = File.read!("docs/threat-model.md")
    assert tm =~ "FLY_API_TOKEN"
    assert tm =~ "deploy.yml"
  end

  # Blue-green deploys (issue 4, ISC-235..240). fly.toml is read as text: the release
  # carries no TOML parser, and these are single settings.
  defp fly, do: File.read!("fly.toml")

  # The lines of one fly.toml table, from its header to the next header.
  defp table(toml, name) do
    case Regex.run(~r/^\[#{Regex.escape(name)}\]\s*\n(.*?)(?=^\s*\[|\z)/ms, toml) do
      [_, body] -> body
      nil -> nil
    end
  end

  @tag isc: 235
  test "ISC-235 fly.toml deploys blue-green" do
    deploy = table(fly(), "deploy")
    assert deploy, "fly.toml has no [deploy] table"
    assert deploy =~ ~r/^\s*strategy\s*=\s*"bluegreen"\s*$/m
    # One strategy line in the whole file, so nothing later overrides it.
    assert length(Regex.scan(~r/^\s*strategy\s*=/m, fly())) == 1
  end

  @tag isc: 236
  test "ISC-236 fly.toml has an HTTP health check" do
    toml = fly()
    assert toml =~ ~r/^\s*\[\[http_service\.checks\]\]\s*$/m
    checks = toml |> String.split("[[http_service.checks]]") |> Enum.at(1)
    assert checks =~ ~r/^\s*path\s*=\s*"\/[a-z]+"\s*$/m
  end

  @tag isc: 237
  test "ISC-237 fly.toml has no volume" do
    refute fly() =~ ~r/^\s*\[\[?mounts\]\]?/m,
           "blue-green cannot deploy a machine with a volume"
  end

  # Sentences wrap in the guide, so read it with every run of white space as one space.
  defp guide, do: "docs/deploy.md" |> File.read!() |> String.replace(~r/\s+/, " ")

  @tag isc: 238
  test "ISC-238 the deploy guide says a deploy runs two machines for a short time" do
    assert guide() =~ "bluegreen"
    assert guide() =~ ~r/two machines (run|exist)[^.]*short time/i
    refute guide() =~ "replaces the one machine"
  end

  @tag isc: 239
  test "ISC-239 the deploy guide says a code sent before the switch is asked for again" do
    assert guide() =~ ~r/sign-in code just before the switch[^.]*asks? for a new one/
  end

  @tag isc: 240
  test "ISC-240 threat model E3 names the deploy overlap as accepted" do
    tm = File.read!("docs/threat-model.md")
    [e3] = Regex.run(~r/^\| E3 \|.*$/m, tm)
    assert e3 =~ "blue-green"
    assert e3 =~ "two machines"
    assert e3 =~ "Accepted:"
    assert e3 =~ "ISC-235"
  end
end
