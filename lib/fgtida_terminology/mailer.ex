defmodule FgtidaTerminology.Mailer do
  @moduledoc "Sends the sign-in code email. Local adapters in dev and test; SMTP from the environment in prod."
  use Swoosh.Mailer, otp_app: :fgtida_terminology

  import Swoosh.Email

  def signin_code(editor, code) do
    from = Application.get_env(:fgtida_terminology, :mail_from, "fg-tida-terminology@localhost")

    new()
    |> to({editor.name, editor.email})
    |> from({"FG-TIDA Terminology", from})
    |> subject("Your FG-TIDA Terminology sign-in code")
    |> text_body("""
    Your sign-in code is #{code}

    It works once, for 10 minutes. If you did not ask for it, ignore this email.
    """)
  end
end
