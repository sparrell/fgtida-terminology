defmodule FgtidaTerminologyWeb.HomeController do
  use FgtidaTerminologyWeb, :controller

  # Search used to live at "/": links shared with a query keep working.
  def show(%{query_string: qs} = conn, _params) when qs != "",
    do: redirect(conn, to: "/search?" <> qs)

  def show(conn, _params),
    do: render(conn, :show, page_title: "Home", whats_new: FgtidaTerminology.WhatsNew.entries())
end
