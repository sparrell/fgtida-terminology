defmodule FgtidaTerminology.Report.Render do
  @moduledoc """
  Turns the generated RST chapters into .docx (pandoc with an ITU-styled reference document)
  and .pdf (pandoc to HTML with ITU-like print CSS, printed by headless Chrome).

  External programs run through `System.cmd/3` with argument lists, never a shell. The Chrome
  binary comes from `$CHROME`, else the macOS default path, else `google-chrome` or
  `chromium` on PATH.
  """

  @mac_chrome "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

  defp priv(file), do: Application.app_dir(:fgtida_terminology, ["priv", "report", file])

  defp pandoc_common(inputs, clause) do
    inputs ++
      [
        "--from=rst",
        "--number-sections",
        "--number-offset=#{clause - 1}",
        "--lua-filter=#{priv("itu.lua")}"
      ]
  end

  @doc "Write `out` (.docx) from the RST `inputs`."
  def docx(inputs, out, clause) do
    run(
      "pandoc",
      pandoc_common(inputs, clause) ++ ["--reference-doc=#{priv("reference.docx")}", "-o", out]
    )
  end

  @doc "Write `out` (.pdf) from the RST `inputs`, via an HTML file beside it."
  def pdf(inputs, out, clause, title) do
    html = Path.rootname(out) <> ".print.html"

    with :ok <-
           run(
             "pandoc",
             pandoc_common(inputs, clause) ++
               [
                 "--standalone",
                 "--to=html5",
                 "--metadata=pagetitle:#{title}",
                 "--css=#{priv("itu-print.css")}",
                 "--embed-resources",
                 "-o",
                 html
               ]
           ),
         {:ok, chrome} <- chrome() do
      result =
        run(chrome, [
          "--headless",
          "--disable-gpu",
          "--no-pdf-header-footer",
          "--print-to-pdf=#{Path.expand(out)}",
          "file://" <> Path.expand(html)
        ])

      File.rm(html)
      result
    end
  end

  defp chrome do
    cond do
      (c = System.get_env("CHROME")) && File.exists?(c) -> {:ok, c}
      File.exists?(@mac_chrome) -> {:ok, @mac_chrome}
      c = System.find_executable("google-chrome") -> {:ok, c}
      c = System.find_executable("chromium") -> {:ok, c}
      true -> {:error, "no Chrome found for PDF output; set CHROME to its path"}
    end
  end

  defp run(cmd, args) do
    exe = if String.contains?(cmd, "/"), do: cmd, else: System.find_executable(cmd)

    if exe do
      case System.cmd(exe, args, stderr_to_stdout: true) do
        {_, 0} -> :ok
        {out, code} -> {:error, "#{Path.basename(cmd)} exited #{code}: #{String.trim(out)}"}
      end
    else
      {:error, "#{cmd} not found on PATH"}
    end
  end
end
