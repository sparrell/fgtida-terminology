defmodule FgtidaTerminology.ReportTest do
  use ExUnit.Case, async: true

  alias FgtidaTerminology.Report
  import FgtidaTerminology.TermsFixtures

  @bib """
  - key: b-ITU-T X.1252
    citation: Recommendation ITU-T X.1252 (04/2021)
    url: "https://www.itu.int/rec/T-REC-X.1252"
  - key: b-ITU-T X.509
    citation: Recommendation ITU-T X.509 (10/2019)
  - key: b-ITU-T Y.3172
    citation: Recommendation ITU-T Y.3172 (2019)
  - key: b-ISO/IEC 22989
    citation: ISO/IEC 22989:2022
  - key: b-ISO 8373:2021
    citation: ISO 8373:2021
  - key: b-NIST
    citation: NIST glossary
  - key: b-Ghost
    missing: true
  - key: b-Unused
    citation: Never cited
  """

  defp entry(id, origin, status, text, extra \\ "") do
    """
    - id: #{id}
      kind: definition
      text: #{text}
      origin: #{origin}
      status: #{status}#{extra}
      attributions:
      - contributor: Duncan Sparrell
        organization: sFractal Consulting
        date: "2026-11-23"
        contribution: FG-TIDA-WG0-047
      status_history:
      - status: #{status}
        date: "2026-11-23"
        by: FG-TIDA-WG0-047
    """
  end

  defp term(name, slug, entries, abbr \\ nil) do
    a = if abbr, do: "abbreviation: #{abbr}\n", else: ""
    "term: #{name}\nslug: #{slug}\n#{a}entries:\n" <> Enum.join(entries)
  end

  defp dir do
    trust =
      term("trust", "trust", [
        entry("trust-x1252", "b-ITU-T X.1252", "fg", "A relationship between entities.", """

          source_notes:
          - |-
            NOTE 1 – based on [b-NIST], kept (sic) verbatim.
          editor_notes:
          - "Editor's note: an editor note"\
        """),
        entry("trust-rejected", "b-ITU-T X.509", "rejected", "Rejected text."),
        entry("trust-wg0", "b-ISO/IEC 22989", "wg0", "A wg0 text.")
      ])

    anchor =
      term("trust anchor", "trust-anchor", [
        entry("anchor-new", "new", "fg", "Our own definition, see [b-ITU-T Y.3172]."),
        entry("anchor-ghost", "b-Ghost", "fg", "From a source nobody listed.")
      ])

    ai =
      term(
        "artificial intelligence",
        "artificial-intelligence",
        [
          entry("ai-iso", "b-ISO 8373:2021", "fg", "Robot-ish intelligence."),
          String.replace(
            entry("ai-prov", "b-ISO/IEC 22989", "fg", "A provision."),
            "kind: definition",
            "kind: provision"
          )
        ],
        "AI"
      )

    group_dir(
      bib: @bib,
      term: trust,
      extra: [{"trust-anchor.yaml", anchor}, {"artificial-intelligence.yaml", ai}]
    )
  end

  defp build!(opts \\ []) do
    {:ok, r} = Report.build(dir(), opts)
    r
  end

  @tag isc: 45
  test "ISC-45 writes a definitions chapter and a references chapter in contribution style" do
    r = build!()
    assert r.definitions =~ ~r/\A\.\. _chapter-definitions:\n\nDefinitions\n=+\n/
    assert r.references =~ ~r/\A\.\. _chapter-references:\n\nBibliography\n=+\n/
    assert r.definitions =~ "**trust** [b-ITU-T X.1252]: A relationship between entities."
    assert r.references =~ "[b-ITU-T X.1252]\n    Recommendation ITU-T X.1252 (04/2021)"
  end

  @tag isc: 54
  test "ISC-54 report carries no cover block and no editor" do
    r = build!()
    text = r.definitions <> r.references

    for bad <- [
          "raw:: latex",
          "Input contribution",
          "Editor:",
          "tr_editor",
          "Contact:",
          "Abstract"
        ] do
      refute text =~ bad, "found #{bad}"
    end
  end

  @tag isc: 74
  test "ISC-74 elsewhere vs new, numbered and sorted by term" do
    d = build!().definitions
    [elsewhere, here] = String.split(d, "Terms defined in this Technical Report")

    assert elsewhere =~ "3.1.1 **artificial intelligence (AI)** [b-ISO 8373:2021]:"
    assert elsewhere =~ "3.1.2 **trust** [b-ITU-T X.1252]:"
    assert elsewhere =~ "3.1.3 **trust anchor** [b-Ghost]:"
    refute elsewhere =~ "[new]"
    assert here =~ "3.2.1 **trust anchor** [new]: Our own definition"
    refute here =~ "[b-ITU-T X.1252]"

    assert build!(clause: 5).definitions =~ "5.1.1 **artificial intelligence (AI)**"
  end

  @tag isc: 74
  test "ISC-74 no new terms gives None." do
    d = build!(statuses: ["wg0"]).definitions
    assert d =~ "3.1.1 **trust** [b-ISO/IEC 22989]: A wg0 text."
    assert d =~ ~r/Terms defined in this Technical Report\n-+\n\nNone\.\n/
  end

  @tag isc: 75
  test "ISC-75 bibliography holds exactly the cited keys, in ITU order" do
    r = build!()
    keys = Regex.scan(~r/^\[(b-[^\]]+)\]$/m, r.references) |> Enum.map(&List.last/1)

    assert keys == [
             "b-ITU-T X.1252",
             "b-ITU-T Y.3172",
             "b-ISO 8373:2021",
             "b-Ghost",
             "b-NIST"
           ]

    refute r.references =~ "b-Unused"
    refute r.references =~ "b-ITU-T X.509"
  end

  @tag isc: 75
  test "ISC-75 ITU order sorts by series then number, numbers before drafts" do
    keys =
      [
        "b-NIST",
        "b-ISO/IEC 22989",
        "b-ITU-T X.1252",
        "b-ITU-T X.509",
        "b-ITU-T F.748.14",
        "b-ITU-T X.Max-trust",
        "b-ISO 8373:2021",
        "b-eIDAS",
        "b-ITU-T Y.4500.3",
        "b-ITU-T Y.3172"
      ]
      |> Enum.sort_by(&Report.itu_order/1)

    assert keys == [
             "b-ITU-T F.748.14",
             "b-ITU-T X.509",
             "b-ITU-T X.1252",
             "b-ITU-T X.Max-trust",
             "b-ITU-T Y.3172",
             "b-ITU-T Y.4500.3",
             "b-ISO 8373:2021",
             "b-ISO/IEC 22989",
             "b-eIDAS",
             "b-NIST"
           ]
  end

  @tag isc: 76
  test "ISC-76 selection: default top of ladder, definitions only, hidden refused" do
    d = build!().definitions
    refute d =~ "A wg0 text."
    refute d =~ "Rejected text."
    refute d =~ "A provision."

    both = build!(statuses: ["fg", "wg0"]).definitions
    assert both =~ "A wg0 text."
    assert both =~ "A relationship between entities."

    assert {:error, msg} = Report.build(dir(), statuses: ["rejected"])
    assert msg =~ "hidden"
    assert {:error, msg} = Report.build(dir(), statuses: ["nope"])
    assert msg =~ "not on the ladder"
  end

  @tag isc: 77
  test "ISC-77 text and notes verbatim; missing citation flagged, not filled" do
    r = build!()
    assert r.definitions =~ "    NOTE 1 – based on [b-NIST], kept (sic) verbatim."
    assert r.definitions =~ "    Editor's note: an editor note"
    assert r.references =~ "[b-Ghost]\n    citation missing\n"
  end

  @tag isc: 77
  test "ISC-77 every committed contributed definition reaches the report verbatim" do
    {:ok, r} = Report.build("data/fgtida", statuses: ["contributed"])

    for p <- Path.wildcard("data/fgtida/terms/*.yaml"),
        {:ok, t} = FgtidaTerminology.Terms.YamlSafe.load_file(p),
        e <- t["entries"],
        e["kind"] == "definition",
        e["status"] == "contributed" do
      assert String.contains?(r.definitions, String.trim(e["text"])), "missing text of #{e["id"]}"

      for n <- (e["source_notes"] || []) ++ (e["editor_notes"] || []),
          line <- String.split(String.trim(n), "\n"),
          line != "" do
        assert String.contains?(r.definitions, "    " <> line), "missing note line of #{e["id"]}"
      end
    end
  end

  @tag isc: 78
  test "ISC-78 empty selection is an error, and the mix task exits non-zero" do
    assert {:error, msg} = Report.build("data/fgtida", statuses: ["fg"])
    assert msg =~ "no definitions at status fg"

    out = tmp_dir("report-empty")

    assert catch_exit(
             ExUnit.CaptureIO.capture_io(:stderr, fn ->
               Mix.Tasks.Terms.Report.run(["--status", "fg", "--out", out])
             end)
           ) == {:shutdown, 1}

    assert File.ls!(out) == []
  end

  @tag isc: 79
  test "ISC-79 pandoc reads the generated RST with --fail-if-warnings" do
    {:ok, r} = Report.build("data/fgtida", statuses: ["contributed"])
    out = tmp_dir("report-rst")
    d = Path.join(out, "d.rst")
    b = Path.join(out, "b.rst")
    File.write!(d, r.definitions)
    File.write!(b, r.references)

    {msg, code} =
      System.cmd("pandoc", ["--fail-if-warnings", "-f", "rst", "-t", "plain", d, b],
        stderr_to_stdout: true
      )

    assert code == 0, msg
    assert msg =~ "3.1.1 2D real person digital human"
  end

  @tag isc: 84
  test "ISC-84 keys printed as citation missing are reported with their citing entries" do
    assert build!().missing == [{"b-Ghost", ["anchor-ghost"]}]

    out = tmp_dir("report-missing")

    err =
      ExUnit.CaptureIO.capture_io(:stderr, fn ->
        ExUnit.CaptureIO.capture_io(fn ->
          Mix.Tasks.Terms.Report.run(["--status", "contributed", "--out", out])
        end)
      end)

    for key <- ["b-NIST", "b-OIX-TFIS", "b-ITU-T Y.2702", "b-ITU-T X.arch-design"] do
      assert err =~ "[#{key}] printed as \"citation missing\""
    end
  end

  @tag isc: 85
  test "ISC-85 definitions of one term follow the bibliography ITU order" do
    {:ok, r} = Report.build("data/fgtida", statuses: ["contributed"])

    [trust_block] =
      Regex.run(
        ~r/(?:^\d\.1\.\d+ \*\*trust\*\* \[[^\]]+\]:.*\n(?:\n|    .*\n)*)+/m,
        r.definitions
      )

    origins =
      Regex.scan(~r/^\d\.1\.\d+ \*\*trust\*\* \[([^\]]+)\]/m, trust_block)
      |> Enum.map(&List.last/1)

    assert length(origins) > 3
    assert origins == Enum.sort_by(origins, &Report.itu_order/1)
  end
end
