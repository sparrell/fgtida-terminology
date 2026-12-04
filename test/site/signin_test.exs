defmodule FgtidaTerminologyWeb.SigninTest do
  # Not async: points the app at a temporary editor list and uses the shared code table.
  use FgtidaTerminologyWeb.ConnCase, async: false

  import ExUnit.CaptureLog
  import FgtidaTerminology.TermsFixtures, only: [tmp_dir: 1]
  alias FgtidaTerminology.{Editors, Auth.Codes}

  # Built from parts so no literal address is in a tracked file (ISC-8).
  @dom "@" <> "example.test"
  @ada "Ada" <> @dom
  @ada_lc "ada" <> @dom
  @bo "bo" <> @dom
  @eve "eve" <> @dom
  @nobody "nobody" <> @dom

  @list """
  - name: Ada Editor
    email: #{@ada}
    organization: Example Org
    role: maintainer
  - name: Bo Proposer
    email: #{@bo}
    organization: Other Org
    role: proposer
  """

  setup do
    dir = tmp_dir("editors")
    file = Path.join(dir, "editors.yaml")
    File.write!(file, @list)
    old = Application.get_env(:fgtida_terminology, :editors_file)
    Application.put_env(:fgtida_terminology, :editors_file, file)
    Codes.reset()

    on_exit(fn ->
      if old,
        do: Application.put_env(:fgtida_terminology, :editors_file, old),
        else: Application.delete_env(:fgtida_terminology, :editors_file)
    end)

    %{editors_file: file}
  end

  defp code_from_mail do
    assert_received {:email, %Swoosh.Email{text_body: body, to: to}}
    [code] = Regex.run(~r/\b(\d{6})\b/, body, capture: :all_but_first)
    {code, to}
  end

  defp request_code(conn, email), do: post(conn, ~p"/signin", %{"signin" => %{"email" => email}})

  defp sign_in(conn, email) do
    request_code(build_conn(), email)
    {code, _} = code_from_mail()
    post(conn, ~p"/signin/code", %{"signin" => %{"email" => email, "code" => code}})
  end

  @tag isc: 150
  test "ISC-150 the editor list lives outside the repo; no file means nobody can sign in", %{
    editors_file: file
  } do
    assert Editors.find(@ada_lc).name == "Ada Editor"
    assert Editors.find(@nobody) == nil

    File.rm!(file)
    assert Editors.find(@ada_lc) == nil
    assert build_conn() |> get(~p"/search") |> html_response(200)

    # the default path is outside the repository
    Application.delete_env(:fgtida_terminology, :editors_file)
    refute String.starts_with?(Editors.path(), File.cwd!())

    # no tracked file holds an editors list
    {files, 0} = System.cmd("git", ["ls-files"])
    refute files =~ "editors.yaml"
  end

  @tag isc: 151
  test "ISC-151 a listed address gets a 6-digit code; the page reads the same either way", %{
    conn: conn
  } do
    listed = conn |> request_code(String.upcase(@ada_lc)) |> html_response(200)
    {code, to} = code_from_mail()
    assert code =~ ~r/^\d{6}$/
    assert [{"Ada Editor", @ada}] = to

    unlisted = build_conn() |> request_code(@eve) |> html_response(200)
    refute_received {:email, _}

    strip = fn h ->
      h
      |> String.replace(~r/value="[^"]*"/, "")
      |> String.replace(~r/<meta name="csrf-token"[^>]*>/, "")
    end

    assert strip.(listed) == strip.(unlisted)
    assert listed =~ "If that address is on the editor list"
  end

  @tag isc: 152
  test "ISC-152 the right code signs in; wrong, reused and expired codes fail; 5 wrong lock out",
       %{conn: conn} do
    conn1 = sign_in(conn, @bo)
    assert redirected_to(conn1) == "/"
    page = conn1 |> recycle() |> get(~p"/") |> html_response(200)
    assert page =~ "Bo Proposer"
    assert page =~ "Sign out"

    # reused
    request_code(build_conn(), @bo)
    {code, _} = code_from_mail()
    assert Codes.verify(@bo, code) == :ok
    assert Codes.verify(@bo, code) == {:error, :invalid}

    # wrong and expired
    request_code(build_conn(), @ada_lc)
    {code2, _} = code_from_mail()
    wrong = if code2 == "000000", do: "111111", else: "000000"
    assert Codes.verify(@ada_lc, wrong) == {:error, :invalid}
    now = System.system_time(:second)
    assert Codes.verify(@ada_lc, code2, now + 601) == {:error, :invalid}

    # the web form shows one message for a bad code
    bad =
      post(build_conn(), ~p"/signin/code", %{
        "signin" => %{"email" => @ada_lc, "code" => wrong}
      })

    assert html_response(bad, 200) =~ "That code did not work"

    # lockout after 5 wrong codes, even with the right one
    Codes.reset()
    request_code(build_conn(), @ada_lc)
    {good, _} = code_from_mail()
    bad_code = if good == "999999", do: "888888", else: "999999"
    t = System.system_time(:second)
    for _ <- 1..5, do: Codes.verify(@ada_lc, bad_code, t)
    assert Codes.verify(@ada_lc, good, t) == {:error, :locked}
    # once the lock ends the code has also expired (10 min), so a new one is needed
    assert Codes.verify(@ada_lc, good, t + 15 * 60 + 1) == {:error, :invalid}
    assert {:ok, _} = Codes.issue(@ada_lc, t + 15 * 60 + 1)
  end

  @tag isc: 153
  test "ISC-153 codes are stored hashed and never logged", %{conn: _conn} do
    log =
      capture_log(fn ->
        request_code(build_conn(), @bo)
        {code, _} = code_from_mail()
        send(self(), {:code, code})

        post(build_conn(), ~p"/signin/code", %{
          "signin" => %{"email" => @bo, "code" => code}
        })
      end)

    assert_received {:code, code}
    refute log =~ code
    refute inspect(:ets.tab2list(Codes.table())) =~ code
  end

  @tag isc: 154
  test "ISC-154 sign out ends the session; the session holds only the email", %{
    conn: conn,
    editors_file: file
  } do
    conn1 = sign_in(conn, @bo)

    assert get_session(conn1) |> Map.take(["editor_email"]) == %{
             "editor_email" => @bo
           }

    refute Enum.any?(Map.values(get_session(conn1)), &(&1 in ["Bo Proposer", "proposer"]))

    # dropping the address from the list ends their access at the next request
    File.write!(
      file,
      "- name: Ada Editor\n  email: #{@ada_lc}\n  organization: X\n  role: maintainer\n"
    )

    refute conn1 |> recycle() |> get(~p"/") |> html_response(200) =~ "Bo Proposer"

    File.write!(file, @list)
    conn2 = sign_in(build_conn(), @bo) |> recycle()
    out = delete(conn2, ~p"/signout")
    assert redirected_to(out) == "/"
    refute out |> recycle() |> get(~p"/") |> html_response(200) =~ "Bo Proposer"
  end

  @tag isc: 155
  test "ISC-155 mail goes to a local adapter outside prod; prod settings come from the environment" do
    assert Application.get_env(:fgtida_terminology, FgtidaTerminology.Mailer)[:adapter] ==
             Swoosh.Adapters.Test

    dev = File.read!("config/dev.exs")
    assert dev =~ "Swoosh.Adapters.Local"
    runtime = File.read!("config/runtime.exs")
    assert runtime =~ ~S|System.fetch_env!("SMTP_HOST")|
    refute File.read!("config/prod.exs") =~ ~r/smtp|password/i
  end
end
