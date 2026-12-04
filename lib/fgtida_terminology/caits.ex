defmodule FgtidaTerminology.Caits do
  @moduledoc """
  What the record spans, for the CAITS page: entries in the default view counted by the
  standards body that published their source, plus `[new]` entries and entries whose
  source records no publisher, and each scanned FG-TIDA work product with its term count.
  """

  alias FgtidaTerminology.Catalog

  def summary(%Catalog{} = c) do
    visible = for t <- c.terms, e <- Catalog.visible(t.entries), do: e
    by_body = Enum.frequencies_by(visible, &Catalog.body_of(c, &1))

    bodies =
      for b <- Catalog.bodies(c), n = Map.get(by_body, b, 0), n > 0, do: %{body: b, count: n}

    new = Enum.count(visible, &(&1.origin == "new"))
    none = Map.get(by_body, nil, 0) - new

    work_products =
      for wp <- Catalog.scanned_work_products(c),
          do: Map.put(wp, :count, MapSet.size(Map.get(c.usage, wp.id, MapSet.new())))

    %{bodies: bodies, new: new, none: none, total: length(visible), work_products: work_products}
  end
end
