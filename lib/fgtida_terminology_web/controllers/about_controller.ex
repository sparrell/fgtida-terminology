defmodule FgtidaTerminologyWeb.AboutController do
  use FgtidaTerminologyWeb, :controller

  def show(conn, _params), do: render(conn, :show, page_title: "About")
end
