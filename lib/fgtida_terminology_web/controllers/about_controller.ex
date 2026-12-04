defmodule FgtidaTerminologyWeb.AboutController do
  use FgtidaTerminologyWeb, :controller

  def show(conn, _params), do: render(conn, :show, page_title: "About")
  def cits(conn, _params), do: render(conn, :cits, page_title: "CITS seen from CAISS")
  def cits(conn, _params), do: render(conn, :cits, page_title: "CITS seen from CAISS")
end
