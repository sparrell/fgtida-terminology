defmodule FgtidaTerminology.ReadmeTest do
  use ExUnit.Case, async: true

  defp section(text, head) do
    [_, rest] = String.split(text, head, parts: 2)
    rest |> String.split("\n## ", parts: 2) |> hd()
  end

  @tag isc: 175
  test "ISC-175 CONTRIBUTING has the three kinds and the two ways for terms" do
    c = File.read!("CONTRIBUTING.md")
    assert Regex.scan(~r/^### (\d)\. /m, c) |> Enum.map(&List.last/1) == ["1", "2", "3"]
    assert c =~ "participation, conduct, and IPR rules"
    assert c =~ "Terminology is already an accepted work product"

    assert c =~
             "**3b, preferred: use the website.** Sign in to the FG-TIDA Terminology website with your email address and a one-time code"

    assert c =~ "howto_html/proposing_terms.html.heex"
    assert c =~ "**3a: a pull request by hand.**"
    assert c =~ "mix terms.validate"
    contrib = section(File.read!("README.md"), "## Contributing")
    assert contrib =~ "CONTRIBUTING.md"
    assert length(String.split(String.trim(contrib), "\n")) <= 3
  end

  @tag isc: 176
  test "ISC-176 README sections, logo, screenshots, how-tos, and every relative link resolves" do
    r = File.read!("README.md")
    assert r =~ "fg-tida-logo.png"
    heads = Regex.scan(~r/^## (.+)$/m, r) |> Enum.map(&List.last/1)

    assert heads == [
             "Features",
             "How-to guides",
             "Contributing",
             "Code of conduct",
             "Building and running",
             "Security",
             "License"
           ]

    assert r =~ "**Status:**"
    assert length(Regex.scan(~r/!\[[^\]]+\]\(docs\/images\//, r)) == 2

    for f <- File.ls!("lib/fgtida_terminology_web/controllers/howto_html"),
        f != "index.html.heex",
        do: assert(r =~ "howto_html/#{f}", f)

    for f <- ~w(CONTRIBUTING.md CODE_OF_CONDUCT.md BUILDING.md SECURITY.md LICENSE),
        do: assert(r =~ "(#{f})", f)

    links =
      Regex.scan(~r/(?:\]\(|src=")([^)"#:]+)[)"#]/, r)
      |> Enum.map(&List.last/1)

    {tracked, 0} = System.cmd("git", ["ls-files"])
    tracked = String.split(tracked, "\n") |> MapSet.new()
    for l <- links, do: assert(MapSet.member?(tracked, l), "untracked or missing: #{l}")
  end

  @tag isc: 177
  test "ISC-177 code of conduct is Contributor Covenant 2.1 with a private contact" do
    cc = File.read!("CODE_OF_CONDUCT.md")
    assert cc =~ "# Contributor Covenant Code of Conduct"
    assert cc =~ "version 2.1"
    refute cc =~ "INSERT CONTACT METHOD"
    assert cc =~ "@sparrell"
    assert cc =~ "security/advisories/new"
    refute cc =~ ~r/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/
  end

  @tag isc: 178
  test "ISC-178 BUILDING holds the commands, requirements, data layout and checks" do
    b = File.read!("BUILDING.md")

    for s <- [
          "## The data",
          "## Commands",
          "## Requirements",
          "## Security",
          "mix terms.spec",
          "scan-history"
        ],
        do: assert(b =~ s, s)

    refute File.read!("README.md") =~ "## Commands"
  end

  @tag isc: 179
  test "ISC-179 issue and pull-request templates exist" do
    for f <-
          ~w(.github/ISSUE_TEMPLATE/site.md .github/ISSUE_TEMPLATE/config.yml .github/pull_request_template.md),
        do: assert(File.exists?(f), f)

    assert File.read!(".github/ISSUE_TEMPLATE/config.yml") =~
             "CONTRIBUTING.md#3-adding-or-changing-terms-and-definitions"
  end
end
