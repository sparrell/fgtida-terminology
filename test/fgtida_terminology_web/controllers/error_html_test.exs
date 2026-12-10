defmodule FgtidaTerminologyWeb.ErrorHTMLTest do
  use FgtidaTerminologyWeb.ConnCase, async: true

  # Bring render_to_string/4 for testing custom views
  import Phoenix.Template, only: [render_to_string: 4]

  # The 404 page is a page with a way out, not the bare "Not Found" text (ISC-295).
  test "renders 404.html" do
    html = render_to_string(FgtidaTerminologyWeb.ErrorHTML, "404", "html", [])
    assert html =~ "Page not found"
    assert html =~ ~s(href="/signin")
  end

  test "renders 500.html" do
    assert render_to_string(FgtidaTerminologyWeb.ErrorHTML, "500", "html", []) ==
             "Internal Server Error"
  end
end
