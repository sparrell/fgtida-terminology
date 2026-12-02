# Tests tagged :source read the submitted contributions (not part of this repo).
# Point TERMS_SOURCE at the contributions directory; the default is the sibling folder.
source = System.get_env("TERMS_SOURCE", Path.expand("../contributions", File.cwd!()))
Application.put_env(:fgtida_terminology, :terms_source, source)

exclude = if File.exists?(Path.join(source, "SUBMITTED.md")), do: [], else: [:source]
ExUnit.start(exclude: exclude)
