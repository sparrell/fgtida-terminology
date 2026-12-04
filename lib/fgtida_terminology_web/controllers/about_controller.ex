defmodule FgtidaTerminologyWeb.AboutController do
  use FgtidaTerminologyWeb, :controller

  def show(conn, _params), do: render(conn, :show, page_title: "About")
  def cits(conn, _params), do: render(conn, :cits, page_title: "CITS seen from CAITS")

  # Generated from the catalog on each request, so the counts always match the data.
  def caits(conn, _params) do
    c = FgtidaTerminology.Catalog.get()
    render(conn, :caits, page_title: "CAITS", summary: FgtidaTerminology.Caits.summary(c))
  end
end
