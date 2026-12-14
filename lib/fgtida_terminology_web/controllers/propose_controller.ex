defmodule FgtidaTerminologyWeb.ProposeController do
  @moduledoc "Propose a definition (ISA F13): signed-in editors only; each proposal becomes a pull request."
  use FgtidaTerminologyWeb, :controller
  require Logger

  alias FgtidaTerminology.{Catalog, ProposalGuard, Proposals}

  plug :require_editor

  # 10 proposals per editor and 20 per client IP in an hour (ISC-199).
  plug :rate_limit when action == :create

  defp rate_limit(conn, o), do: FgtidaTerminologyWeb.RateLimitPlug.propose(conn, o)

  def new(conn, _params), do: form(conn, 200, %{}, [])

  def create(conn, %{"proposal" => params}) when is_map(params) do
    editor = conn.assigns.current_editor
    c = Catalog.get()
    {_slug, path} = Proposals.target(c, params["term"])

    with {:ok, current, sha} <- Proposals.fetch_main(path),
         {:ok, p} <- Proposals.build(params, editor, c, current, Date.utc_today()),
         {:ok, url} <-
           ProposalGuard.once(ProposalGuard.key(editor, p), fn ->
             Proposals.open_pr(p, editor, sha)
           end) do
      render(conn, :done, page_title: "Proposal sent", url: url, proposal: p)
    else
      {:error, errs} -> form(conn, 422, params, List.wrap(errs))
    end
  end

  def create(conn, _), do: form(conn, 422, %{}, ["The form was empty."])

  defp form(conn, status, values, errors) do
    c = Catalog.get()

    conn
    |> put_status(status)
    |> render(:new,
      page_title: "Contribute term[src]:definition",
      values: values,
      errors: errors,
      terms: Enum.map(c.terms, & &1.term),
      sources: Enum.map(c.bib_list, & &1.key)
    )
  end

  defp require_editor(conn, _) do
    if conn.assigns[:current_editor],
      do: conn,
      else:
        (
          Logger.warning("refused: #{conn.request_path} needs a signed-in editor")
          conn |> redirect(to: ~p"/signin") |> halt()
        )
  end
end
