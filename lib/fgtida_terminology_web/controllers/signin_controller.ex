defmodule FgtidaTerminologyWeb.SigninController do
  use FgtidaTerminologyWeb, :controller

  alias FgtidaTerminology.{Editors, Mailer}
  alias FgtidaTerminology.Auth.Codes

  @max_email 254

  def new(conn, _params), do: render(conn, :new, page_title: "Sign in", step: :email, email: "")

  # The reply is the same whether or not the address is on the list.
  def request(conn, %{"signin" => %{"email" => email}}) when is_binary(email) do
    email = email |> String.slice(0, @max_email) |> Editors.normalize()

    with %{} = editor <- Editors.find(email),
         {:ok, code} <- Codes.issue(email) do
      Mailer.deliver(Mailer.signin_code(editor, code))
    end

    render(conn, :new, page_title: "Sign in", step: :code, email: email)
  end

  def request(conn, _), do: new(conn, %{})

  def verify(conn, %{"signin" => %{"email" => email, "code" => code}})
      when is_binary(email) and is_binary(code) do
    email = email |> String.slice(0, @max_email) |> Editors.normalize()
    code = code |> String.trim() |> String.slice(0, 6)

    with %{} <- Editors.find(email), :ok <- Codes.verify(email, code) do
      conn
      |> configure_session(renew: true)
      |> put_session("editor_email", email)
      |> redirect(to: ~p"/")
    else
      _ ->
        conn
        |> put_flash(:error, "That code did not work. Ask for a new one if it has expired.")
        |> render(:new, page_title: "Sign in", step: :code, email: email)
    end
  end

  def verify(conn, _), do: new(conn, %{})

  def delete(conn, _params) do
    conn |> configure_session(drop: true) |> redirect(to: ~p"/")
  end
end
