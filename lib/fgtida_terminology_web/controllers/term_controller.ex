defmodule FgtidaTerminologyWeb.TermController do
  use FgtidaTerminologyWeb, :controller

  alias FgtidaTerminology.Catalog

  def show(conn, %{"slug" => slug}) do
    c = Catalog.get()

    case c.by_slug[slug] do
      nil ->
        conn
        |> put_status(:not_found)
        |> put_view(FgtidaTerminologyWeb.ErrorHTML)
        |> render(:"404")

      t ->
        render(conn, :show,
          catalog: c,
          term: t,
          visible: Catalog.visible(t.entries),
          hidden: Enum.filter(t.entries, & &1.hidden?),
          used_by: Catalog.used_by(c, t.slug),
          page_title: t.term
        )
    end
  end

  def licences(conn, _params) do
    render(conn, :licences, catalog: Catalog.get(), page_title: "Licences")
  end

  def bibliography(conn, _params) do
    render(conn, :bibliography, catalog: Catalog.get(), page_title: "Bibliography")
  end
end
