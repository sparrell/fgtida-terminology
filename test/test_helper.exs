# Tests tagged :source read the submitted contributions (not part of this repo).
# Point TERMS_SOURCE at the contributions directory; the default is the sibling folder.
source = System.get_env("TERMS_SOURCE", Path.expand("../contributions", File.cwd!()))
Application.put_env(:fgtida_terminology, :terms_source, source)

# Tests tagged :manifest_source read the contributions the import manifests name (a copy of
# the WG0 documents from the datatracker). Point TERMS_MANIFEST_SOURCE at that folder.
manifest_source =
  System.get_env("TERMS_MANIFEST_SOURCE", Path.expand("../datatracker/wg0", File.cwd!()))

Application.put_env(:fgtida_terminology, :manifest_source, manifest_source)

exclude =
  if(File.exists?(Path.join(source, "SUBMITTED.md")), do: [], else: [:source]) ++
    if File.dir?(manifest_source), do: [], else: [:manifest_source]

ExUnit.start(exclude: exclude)
