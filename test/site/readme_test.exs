defmodule FgtidaTerminology.ReadmeTest do
  use ExUnit.Case, async: true

  @tag isc: 175
  test "ISC-175 README names the three kinds of contribution and the two ways for terms" do
    r = File.read!("README.md")
    [_, contrib] = String.split(r, "## Contributing", parts: 2)
    [contrib | _] = String.split(contrib, "\n## ", parts: 2)

    heads = Regex.scan(~r/^### (\d)\. /m, contrib) |> Enum.map(&List.last/1)
    assert heads == ["1", "2", "3"]
    assert contrib =~ "participation, conduct, and IPR rules"
    assert contrib =~ "Terminology is already an accepted work product"
    assert contrib =~ "**3b, preferred: use the website.**"
    assert contrib =~ "howto_html/proposing_terms.html.heex"
    assert contrib =~ "**3a: a pull request by hand.**"
    assert contrib =~ "data/fgtida/terms"
    assert contrib =~ "mix terms.validate"
  end
end
