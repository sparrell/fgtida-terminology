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
end
