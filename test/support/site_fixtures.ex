defmodule FgtidaTerminology.SiteFixtures do
  @moduledoc "A small group directory for site tests: overlapping terms, a see override, a hidden entry, risky text."

  import FgtidaTerminology.TermsFixtures, only: [group_dir: 1]

  def entry(id, text, opts \\ []) do
    status = Keyword.get(opts, :status, "contributed")
    see = Keyword.get(opts, :see, "")

    notes =
      case Keyword.get(opts, :notes) do
        nil -> ""
        {src, ed} -> "  source_notes:\n  - #{inspect(src)}\n  editor_notes:\n  - #{inspect(ed)}\n"
      end

    """
    - id: #{id}
      kind: definition
      text: #{inspect(text)}
      origin: b-ITU-T X.1252
    #{see}#{notes}  status: #{status}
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

  def dir do
    bib = """
    - key: b-ITU-T X.1252
      citation: Recommendation ITU-T X.1252 (04/2021)
      url: "https://www.itu.int/rec/T-REC-X.1252"
    - key: b-Evil
      citation: An evil source
      url: "javascript:alert(1)"
    """

    trust =
      "term: trust\nslug: trust\nentries:\n" <>
        entry(
          "trust-1",
          "Trust is confidence in a trust anchor or an Entity. <script>alert(1)</script> **firm** [b-ITU-T X.1252]"
        ) <>
        entry("trust-old", "An old rejected wording.", status: "rejected")

    anchor =
      "term: trust anchor\nslug: trust-anchor\nentries:\n" <>
        entry(
          "trust-anchor-1",
          "An authoritative entity for which trust is assumed between two entities."
        ) <>
        entry(
          "trust-anchor-2",
          "A key that is trusted. Trust anchors are listed; trustees are not."
        )

    entity =
      "term: entity\nslug: entity\nentries:\n" <>
        entry(
          "entity-1",
          "Something that has a separate existence and can be relied on; see trust.",
          see: "  see:\n    trust: trust-anchor-2\n",
          notes:
            {"NOTE – A trust anchor is one kind of entity.", "[Editor’s Note] Compare trust."}
        )

    group_dir(
      bib: bib,
      term: trust,
      extra: [{"trust-anchor.yaml", anchor}, {"entity.yaml", entity}],
      group: """
      name: TEST
      title: Test group
      ladder: [contributed, wg0, fg]
      off_ladder: [rejected, withdrawn, superseded]
      hidden: [rejected, withdrawn, superseded]
      key_prefix: b-
      output_path: output/test
      tr_editor:
      """
    )
  end
end
