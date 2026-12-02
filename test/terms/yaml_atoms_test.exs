defmodule FgtidaTerminology.Terms.YamlAtomsTest do
  # Not async: the atom table is global, so other tests loading code would add noise.
  use ExUnit.Case, async: false

  alias FgtidaTerminology.Terms.YamlSafe

  @tag isc: 27
  test "ISC-27 loading YAML creates no atoms from input" do
    # Warm up so the parser's own modules are loaded before counting.
    {:ok, _} = YamlSafe.load_string("warm: up\nlist: [1, two]\n")

    keys = for i <- 1..200, do: "zz_unknown_key_#{System.unique_integer([:positive])}_#{i}"
    yaml = Enum.map_join(keys, "", &"#{&1}: :#{&1}_value\n")
    before = :erlang.system_info(:atom_count)
    {:ok, doc} = YamlSafe.load_string(yaml)
    after_count = :erlang.system_info(:atom_count)

    assert map_size(doc) == 200
    assert Enum.all?(Map.keys(doc), &is_binary/1)
    assert after_count - before == 0
  end
end
