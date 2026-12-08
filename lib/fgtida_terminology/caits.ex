defmodule FgtidaTerminology.Caits do
  @moduledoc """
  What the record spans, for the CAITS page: entries in the default view counted by the
  standards body that published their source, plus `[new]` entries and entries whose
  source records no publisher, and each scanned FG-TIDA work product with its term count.
  """

  alias FgtidaTerminology.Catalog

  def summary(%Catalog{} = c) do
    visible = for t <- c.terms, e <- Catalog.visible(t.entries), do: e
    # Counted at the top-level body, so every entry falls in exactly one row.
    by_body =
      Enum.frequencies_by(visible, fn e ->
        b = Catalog.body_of(c, e)
        b && Catalog.root(c, b)
      end)

    bodies =
      for b <- Catalog.bodies(c),
          Catalog.root(c, b) == b,
          n = Map.get(by_body, b, 0),
          n > 0,
          do: %{body: b, name: Catalog.body_name(c, b), count: n}

    new = Enum.count(visible, &(&1.origin == "new"))
    none = Map.get(by_body, nil, 0) - new

    work_products =
      for wp <- Catalog.scanned_work_products(c),
          do: Map.put(wp, :count, MapSet.size(Map.get(c.usage, wp.id, MapSet.new())))

    %{bodies: bodies, new: new, none: none, total: length(visible), work_products: work_products}
  end
end
