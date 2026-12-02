defmodule FgtidaTerminology.Terms.YamlTest do
  use ExUnit.Case, async: true

  alias FgtidaTerminology.Terms.{YamlSafe, YamlEmit, Validator}
  import FgtidaTerminology.TermsFixtures

  describe "ISC-26 malformed or oversized YAML is reported, never raised" do
    @tag isc: 26
    test "malformed file gives file and line, validator exits non-zero" do
      dir = group_dir(extra: [{"broken.yaml", "term: x\nentries:\n  - id: [unclosed\n"}])
      errors = Validator.validate_dir(dir)
      broken = Enum.find(errors, &String.ends_with?(&1.file, "broken.yaml"))
      assert broken, "the broken file is named"
      assert is_integer(broken.line)

      {out, code} =
        System.cmd(
          "mix",
          ["terms.validate", "--data", Path.dirname(dir), "--group", Path.basename(dir)],
          stderr_to_stdout: true
        )

      assert code != 0
      assert out =~ "broken.yaml:"
      refute out =~ "** ("
      refute out =~ "stacktrace"
    end

    @tag isc: 26
    test "oversized file is refused before parsing" do
      dir = tmp_dir("big")
      path = Path.join(dir, "big.yaml")
      File.write!(path, String.duplicate("a: b\n", div(YamlSafe.max_bytes(), 5) + 10))
      assert {:error, %{file: ^path, message: msg}} = YamlSafe.load_file(path)
      assert msg =~ "limit"
    end

    @tag isc: 26
    test "deep nesting is refused" do
      deep = Enum.reduce(1..40, "x", fn _, acc -> "[#{acc}]" end)
      assert {:error, %{message: msg}} = YamlSafe.load_string("a: #{deep}\n")
      assert msg =~ "deeper"
    end
  end

  test "emitted YAML reads back to the same values" do
    samples = [
      "plain",
      "a: colon inside",
      "true",
      "123",
      "\"quoted\" text with ‘curly’ and — dashes, and a long enough tail to become a block literal",
      "  leading space that is long enough to not be a literal block, padded out with more words",
      "line\nbreak",
      "<script>alert(1)</script>",
      "# not a comment",
      "- not a list",
      "[DRAFT] bracket start"
    ]

    doc = [{"items", samples}, {"map", [{"k", "v: w"}, {"n", 3}, {"b", true}]}]
    {:ok, back} = YamlSafe.load_string(YamlEmit.encode(doc))
    assert back["items"] == samples
    assert back["map"] == %{"k" => "v: w", "n" => 3, "b" => true}
  end
end
