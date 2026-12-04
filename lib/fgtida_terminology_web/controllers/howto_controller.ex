defmodule FgtidaTerminologyWeb.HowtoController do
  use FgtidaTerminologyWeb, :controller

  alias FgtidaTerminologyWeb.HowtoHTML

  def index(conn, _params) do
    render(conn, :index, pages: HowtoHTML.pages(), page_title: "How-to")
  end

  # The slug is only ever compared against the fixed page list, never used as a path.
  def show(conn, %{"slug" => slug}) do
    case Enum.find(HowtoHTML.pages(), &(&1.slug == slug)) do
      nil ->
        conn
        |> put_status(:not_found)
        |> put_view(FgtidaTerminologyWeb.ErrorHTML)
        |> render(:"404")

      page ->
        render(conn, page.template, page: page, page_title: page.title)
    end
  end
end
