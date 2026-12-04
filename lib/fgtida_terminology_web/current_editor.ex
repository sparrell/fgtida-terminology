defmodule FgtidaTerminologyWeb.CurrentEditor do
  @moduledoc """
  Looks up the signed-in editor on every request. The session holds only the address; the
  name and role come from the editor list each time, so removing someone from the list
  ends their access at their next request.
  """
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    editor =
      with email when is_binary(email) <- get_session(conn, "editor_email"),
           %{} = ed <- FgtidaTerminology.Editors.find(email) do
        ed
      else
        _ -> nil
      end

    assign(conn, :current_editor, editor)
  end
end
