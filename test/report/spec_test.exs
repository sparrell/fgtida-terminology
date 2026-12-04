defmodule FgtidaTerminology.SpecTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  import FgtidaTerminology.TermsFixtures, only: [tmp_dir: 1]
  alias FgtidaTerminology.Spec
  alias FgtidaTerminology.Terms.{TermYaml, YamlSafe}

  # A copy of the real data with a few entries moved up the ladder.
  defp fixture(moves) do
    root = tmp_dir("spec")
    dir = Path.join(root, "fgtida")
    File.cp_r!("data/fgtida", dir)

    for {slug, index, status} <- moves do
      path = Path.join(dir, "terms/#{slug}.yaml")
      {:ok, t} = YamlSafe.load_file(path)

      entries =
        List.update_at(t["entries"], index, fn e ->
          h = %{"status" => status, "date" => "2026-12-04", "by" => "test"}
          %{e | "status" => status, "status_history" => e["status_history"] ++ [h]}
        end)

      File.write!(path, TermYaml.encode(%{t | "entries" => entries}))
    end

    {root, dir}
  end

  @moves [
    {"trust", 1, "wg0"},
    {"trust", 2, "fg"},
    {"artificial-intelligence", 0, "wg0"},
    {"agent-client", 0, "wg0"},
    {"accountability-record", 0, "maintainer-approved"}
  ]

  defp defs(r), do: r.files["chapters/04_definitions.rst"]

  defp entry_text(dir, slug, i) do
    {:ok, t} = YamlSafe.load_file(Path.join(dir, "terms/#{slug}.yaml"))
    t["entries"] |> Enum.at(i) |> Map.get("text") |> String.trim() |> String.slice(0, 60)
  end

  @tag isc: 166
  test "ISC-166 the TR and TS how-to explains the difference", %{conn: conn} do
    html = conn |> get(~p"/howto/tr-and-ts") |> html_response(200)
    assert html =~ "wg0" and html =~ "fg"
    assert html =~ "TBD"
    assert html =~ "not yet"
    assert html =~ "mix terms.spec"
    assert conn |> get(~p"/howto") |> html_response(200) =~ "/howto/tr-and-ts"
  end

  @tag isc: 167
  test "ISC-167 only wg0 and fg definitions reach the TS" do
    {_root, dir} = fixture(@moves)
    {:ok, r} = Spec.build(dir)
    assert r.approved == 4
    d = defs(r)
    assert d =~ entry_text(dir, "trust", 1)
    assert d =~ entry_text(dir, "agent-client", 0)
    refute d =~ entry_text(dir, "accountability-record", 0)
    refute d =~ entry_text(dir, "trust", 3)
  end

  @tag isc: 168
  test "ISC-168 spec-template layout with the ITU TS clauses" do
    {_root, dir} = fixture(@moves)
    {:ok, r} = Spec.build(dir)

    chapters = ~w(01_scope 02_references 03_abbreviations 04_definitions 05_bibliography)

    assert Map.keys(r.files) |> Enum.sort() ==
             Enum.sort(["index.rst" | Enum.map(chapters, &"chapters/#{&1}.rst")])

    index = r.files["index.rst"]

    for h <- ["Abstract", "History", "Authors", "Keywords", "Note", ":numbered:"],
        do: assert(index =~ h, h)

    assert index =~ "informative"
    refute index =~ "Contact"

    positions = for c <- chapters, do: :binary.match(index, "chapters/#{c}") |> elem(0)
    assert positions == Enum.sort(positions)

    assert r.files["chapters/01_scope.rst"] =~ "Scope\n====="
    assert r.files["chapters/03_abbreviations.rst"] =~ "Abbreviations and acronyms"
    d = defs(r)
    assert d =~ "Terms defined elsewhere" and d =~ "Terms defined in this Technical Specification"
    assert d =~ ~r/^4\.1\.1 \*\*/m
    assert d =~ ~r/^4\.2\.1 \*\*agent client\*\* \[new\]/m
  end

  @tag isc: 169
  test "ISC-169 required terms always appear, TBD until approved; a missing slug is an error" do
    {_root, dir} = fixture(@moves)
    {:ok, g} = YamlSafe.load_file(Path.join(dir, "group.yaml"))
    assert g["ts"]["required_terms"] == ~w(trust identity human agentic-ai)
    {:ok, r} = Spec.build(dir)
    d = defs(r)

    for t <- ["identity", "human", "agentic AI"],
        do: assert(d =~ ~r/^4\.1\.\d+ \*\*#{t}\*\*: TBD\.$/m, t)

    refute d =~ ~r/\*\*trust\*\*: TBD/
    assert Enum.sort(r.tbd) == Enum.sort(["identity", "human", "agentic AI"])

    File.write!(
      Path.join(dir, "group.yaml"),
      String.replace(File.read!(Path.join(dir, "group.yaml")), "- agentic-ai", "- no-such-term")
    )

    assert {:error, msg} = Spec.build(dir)
    assert msg =~ "no-such-term"
  end

  @tag isc: 170
  test "ISC-170 several approved definitions are all listed and flagged" do
    {_root, dir} = fixture(@moves)
    {:ok, r} = Spec.build(dir)
    d = defs(r)
    assert length(Regex.scan(~r/^4\.\d\.\d+ \*\*trust\*\* \[/m, d)) == 2
    assert d =~ "has not yet chosen"
    assert r.several == ["trust"]
    refute d =~ ~r/agent client.*\n\n.*has not yet chosen/
  end

  @tag isc: 171
  test "ISC-171 abbreviations only of terms in the TS" do
    {_root, dir} = fixture(@moves)
    {:ok, r} = Spec.build(dir)
    a = r.files["chapters/03_abbreviations.rst"]
    assert a =~ ~r/^AI\s+artificial intelligence$/m
    refute a =~ "PEP"
    refute a =~ "RoT"
  end

  @tag isc: 172
  test "ISC-172 the bibliography is exactly the cited keys" do
    {_root, dir} = fixture(@moves)
    {:ok, r} = Spec.build(dir)
    bib = r.files["chapters/05_bibliography.rst"]
    listed = Regex.scan(~r/^\[(b-[^\]]+)\]$/m, bib) |> Enum.map(&List.last/1)

    cited =
      Regex.scan(~r/\[(b-[^\]]+)\]/, defs(r))
      |> Enum.map(&List.last/1)
      |> Enum.uniq()

    assert Enum.sort(listed) == Enum.sort(cited)
    assert listed == Enum.sort_by(listed, &FgtidaTerminology.Report.itu_order/1)
  end

  @tag isc: 173
  test "ISC-173 mix terms.spec writes the set; with nothing approved it still writes" do
    {root, _dir} = fixture([])
    out = Path.join(root, "out")

    msg =
      ExUnit.CaptureIO.capture_io(fn ->
        Mix.Tasks.Terms.Spec.run(["--data", root, "--out", out, "--format", "docx"])
      end)

    assert msg =~ "0 approved"
    assert File.read!(Path.join(out, "chapters/04_definitions.rst")) =~ "**trust**: TBD."
    assert File.exists?(Path.join(out, "index.rst"))
    assert File.stat!(Path.join(out, "ts.docx")).size > 5000
  end

  @tag isc: 174
  test "ISC-174 no email address in the TS output" do
    {_root, dir} = fixture(@moves)
    {:ok, r} = Spec.build(dir)

    for {name, text} <- r.files,
        do: refute(text =~ ~r/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/, name)
  end
end
