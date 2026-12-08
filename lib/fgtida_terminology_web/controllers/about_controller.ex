defmodule FgtidaTerminologyWeb.AboutController do
  use FgtidaTerminologyWeb, :controller

  def show(conn, _params), do: render(conn, :show, page_title: "About")
  def cits(conn, _params), do: render(conn, :cits, page_title: "CITS seen from CAITS")

  # The contact address comes from PRIVACY_CONTACT at run time, so no address is in the
  # repository and FG-TIDA can change it at handover (ISC-267). Anything that is not shaped
  # like one address is ignored, so a bad setting can never put markup or a second
  # recipient in the mail link.
  def privacy(conn, _params) do
    render(conn, :privacy, page_title: "Privacy note", contact: contact())
  end

  defp contact do
    case Application.get_env(:fgtida_terminology, :privacy_contact) do
      c when is_binary(c) ->
        c = String.trim(c)
        if c =~ ~r/\A[^\s@<>"',;:?&]+@[^\s@<>"',;:?&]+\.[^\s@<>"',;:?&]+\z/, do: c

      _ ->
        nil
    end
  end

  # Generated from the catalog on each request, so the counts always match the data.
  def caits(conn, _params) do
    c = FgtidaTerminology.Catalog.get()
    render(conn, :caits, page_title: "CAITS", summary: FgtidaTerminology.Caits.summary(c))
  end
end
