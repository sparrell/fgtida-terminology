defmodule FgtidaTerminologyWeb.SigninController do
  use FgtidaTerminologyWeb, :controller
  require Logger

  alias FgtidaTerminology.{Editors, Mailer}
  alias FgtidaTerminology.Auth.Codes
  alias FgtidaTerminologyWeb.CurrentEditor

  @max_email 254

  # Sign-in pages are never cached (ISC-190).
  plug :no_store

  # 10 sign-in posts per client IP in 10 minutes (ISC-198).
  plug :rate_limit when action in [:request, :verify]

  defp rate_limit(conn, o), do: FgtidaTerminologyWeb.RateLimitPlug.signin(conn, o)

  defp no_store(conn, _), do: put_resp_header(conn, "cache-control", "no-store")

  # The random value that ties a code to this browser (ISC-188).
  defp browser_binding(conn) do
    case get_session(conn, "signin_binding") do
      b when is_binary(b) ->
        {conn, b}

      _ ->
        b = Base.url_encode64(:crypto.strong_rand_bytes(16))
        {put_session(conn, "signin_binding", b), b}
    end
  end

  def new(conn, _params), do: render(conn, :new, page_title: "Sign in", step: :email, email: "")

  # The reply is the same whether or not the address is on the list.
  def request(conn, %{"signin" => %{"email" => email}}) when is_binary(email) do
    email = email |> String.slice(0, @max_email) |> Editors.normalize()
    {conn, bound} = browser_binding(conn)

    with %{} = editor <- Editors.find(email) do
      case Codes.issue(email, System.system_time(:second), bound) do
        {:ok, code} -> send_code(editor, code)
        {:error, :locked} -> Logger.warning("sign-in locked: code refused for #{editor.name}")
        {:error, :too_soon} -> :ok
      end
    end

    render(conn, :new, page_title: "Sign in", step: :code, email: email)
  end

  def request(conn, _), do: new(conn, %{})

  def verify(conn, %{"signin" => %{"email" => email, "code" => code}})
      when is_binary(email) and is_binary(code) do
    email = email |> String.slice(0, @max_email) |> Editors.normalize()
    code = code |> String.trim() |> String.slice(0, 6)

    # Auth events are logged by editor name, never by address or code (ISC-186).
    editor = Editors.find(email)
    bound = get_session(conn, "signin_binding") || ""
    now = System.system_time(:second)

    with %{} <- editor, :ok <- Codes.verify(email, code, now, bound) do
      Logger.info("sign-in ok: #{editor.name}")

      email
      |> CurrentEditor.session_for(now)
      |> Enum.reduce(configure_session(conn, renew: true), fn {k, v}, c ->
        put_session(c, k, v)
      end)
      |> delete_session("signin_binding")
      |> redirect(to: ~p"/")
    else
      result ->
        who = if editor, do: editor.name, else: "an address not on the list"

        case result do
          {:error, :locked} -> Logger.warning("sign-in locked: #{who}")
          _ -> Logger.warning("sign-in failed: #{who}")
        end

        conn
        |> put_flash(:error, "That code did not work. Ask for a new one if it has expired.")
        |> render(:new, page_title: "Sign in", step: :code, email: email)
    end
  end

  def verify(conn, _), do: new(conn, %{})

  # Signing out ends every session of this editor, not only this browser's (ISC-189).
  # A code that was or could not be mailed is logged by editor name, never with the code (ISC-196, ISC-219).
  # The deliver function is an app setting so tests can make delivery fail.
  defp send_code(editor, code) do
    deliver = Application.get_env(:fgtida_terminology, :mailer_deliver, &Mailer.deliver/1)

    case deliver.(Mailer.signin_code(editor, code)) do
      {:ok, _} ->
        # A delivered code is logged too, by editor name only (ISC-219).
        Logger.info("sign-in code sent to #{editor.name}")

      {:error, reason} ->
        Logger.error("sign-in code not sent to #{editor.name}: #{inspect(reason)}")
    end
  end

  def delete(conn, _params) do
    if email = get_session(conn, "editor_email"), do: Codes.revoke(email)

    # The browser also drops what the site stored (ASVS V14.3.1, ISC-195).
    conn
    |> put_resp_header("clear-site-data", ~s("cache", "cookies", "storage"))
    |> configure_session(drop: true)
    |> redirect(to: ~p"/")
  end
end
