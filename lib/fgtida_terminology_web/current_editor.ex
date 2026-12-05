defmodule FgtidaTerminologyWeb.CurrentEditor do
  @moduledoc """
  Looks up the signed-in editor on every request. The session holds the address and
  when and where it was made, never the editor's name or role: those come from the editor
  list each time, so removing someone from the list ends their access at their next
  request.

  A session is valid only while all of these hold (ISC-185, ISC-189):

    * signed in at most 12 hours ago (absolute limit),
    * used within the last 2 hours (idle limit; each request renews it),
    * made in this run of the app (a restart ends every session),
    * made since that editor last signed out (sign-out ends every copy of the cookie).

  Responses to a signed-in editor are marked `Cache-Control: no-store` (ISC-190).
  """
  import Plug.Conn

  alias FgtidaTerminology.{Editors, Auth.Codes}

  @max_age 12 * 3600
  @idle 2 * 3600

  @doc "How long a sign-in lasts, in seconds (ISC-185)."
  def max_age, do: @max_age

  @doc "The session values a fresh sign-in of `email` at `now` holds."
  def session_for(email, now) do
    %{
      "editor_email" => email,
      "signed_in_at" => now,
      "seen_at" => now,
      "boot" => Codes.boot(),
      "gen" => Codes.gen(email)
    }
  end

  def init(opts), do: opts

  def call(conn, _opts) do
    now = System.system_time(:second)
    s = get_session(conn)

    editor =
      with email when is_binary(email) <- s["editor_email"],
           at when is_integer(at) <- s["signed_in_at"],
           seen when is_integer(seen) <- s["seen_at"],
           true <- now - at <= @max_age,
           true <- now - seen <= @idle,
           true <- s["boot"] == Codes.boot(),
           true <- s["gen"] == Codes.gen(email),
           %{} = ed <- Editors.find(email) do
        ed
      else
        _ -> nil
      end

    if editor do
      conn
      |> put_session("seen_at", now)
      |> put_resp_header("cache-control", "no-store")
      |> assign(:current_editor, editor)
    else
      assign(conn, :current_editor, nil)
    end
  end
end
