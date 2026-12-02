defmodule FgtidaTerminology.TermsFixtures do
  @moduledoc "Builds small, valid group directories in a temp folder for validator and importer tests."

  def tmp_dir(name) do
    dir =
      Path.join(System.tmp_dir!(), "fgtida-test-#{name}-#{System.unique_integer([:positive])}")

    File.rm_rf!(dir)
    File.mkdir_p!(dir)
    dir
  end

  @group """
  name: TEST
  ladder: [contributed, wg0, fg]
  off_ladder: [rejected, withdrawn, superseded]
  key_prefix: b-
  output_path: output/test
  tr_editor:
  """

  @bib """
  - key: b-ITU-T X.1252
    citation: Recommendation ITU-T X.1252 (04/2021)
  """

  @term """
  term: trust
  slug: trust
  entries:
  - id: trust-x-1252-2021
    kind: definition
    text: A relationship between entities.
    origin: b-ITU-T X.1252
    clause: "6.81"
    source_notes:
    - "NOTE 1 - a source note"
    editor_notes:
    - "Editor's note: an editor note"
    status: contributed
    attributions:
    - contributor: Duncan Sparrell
      organization: sFractal Consulting
      date: "2026-11-23"
      contribution: FG-TIDA-WG0-047
    status_history:
    - status: contributed
      date: "2026-11-23"
      by: FG-TIDA-WG0-047
  """

  @doc "A valid group dir. `term` replaces the trust.yaml text; extra files are {name, text}."
  def group_dir(opts \\ []) do
    dir = tmp_dir("group")
    File.mkdir_p!(Path.join(dir, "terms"))
    File.write!(Path.join(dir, "group.yaml"), Keyword.get(opts, :group, @group))
    File.write!(Path.join(dir, "bibliography.yaml"), Keyword.get(opts, :bib, @bib))
    File.write!(Path.join(dir, "terms/trust.yaml"), Keyword.get(opts, :term, @term))

    for {name, text} <- Keyword.get(opts, :extra, []),
        do: File.write!(Path.join(dir, "terms/#{name}"), text)

    dir
  end

  def term_text, do: @term

  @doc "Two fake contributions sharing a term, plus an import dir."
  def contributions_dir(opts \\ []) do
    dir = tmp_dir("contrib")
    extra_line = Keyword.get(opts, :extra_line, "")

    File.write!(Path.join(dir, "SUBMITTED.md"), """
    | Doc no. | Title | Package | Submitted (UTC) |
    |---|---|---|---|
    | FG-TIDA-WG0-901 | A | one/pkg-one.zip | 2026-11-20 05:00 |
    | FG-TIDA-WG0-902 | B | two/pkg-two.zip | 2026-11-21 ~06:00 |
    """)

    defs = fn body ->
      """
      .. _chapter-definitions:

      Candidate definitions
      =====================

      Intro prose.

      Terms
      -----

      #{body}
      """
    end

    one = """
    **trust** [b-ITU-T X.1252, 6.81]: A relationship between entities.

        NOTE 1 – a note (sic).

    **trusty** [b-ITU-T X.1252]: <script>alert(1)</script> text.
    #{extra_line}
    """

    two = """
    **trust** [b-ITU-T X.1252, 6.81]: A relationship
    between entities.

        NOTE 1 – a note (sic).

    **trust anchor** [b-ITU-T X.1252]: [DRAFT] An anchor.
    """

    refs = """
    .. _chapter-references:

    Bibliography
    ============

    [b-ITU-T X.1252]
        Recommendation ITU-T X.1252 (04/2021), *Baseline identity management terms and definitions*.
    """

    for {d, body} <- [{"one/pkg-one", one}, {"two/pkg-two", two}] do
      ch = Path.join([dir, d, "src/doc/chapters"])
      File.mkdir_p!(ch)
      File.write!(Path.join(ch, "02_definitions.rst"), defs.(body))
      File.write!(Path.join(ch, "07_references.rst"), refs)
    end

    imp = Path.join(dir, "_import")
    File.mkdir_p!(imp)

    File.write!(
      Path.join(imp, "import.yaml"),
      "contributor: Test Person\norganization: Test Org\n"
    )

    File.write!(Path.join(imp, "keymap.yaml"), "[]\n")
    {dir, imp}
  end
end
