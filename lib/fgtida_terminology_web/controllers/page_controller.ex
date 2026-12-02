defmodule FgtidaTerminologyWeb.PageController do
  use FgtidaTerminologyWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
