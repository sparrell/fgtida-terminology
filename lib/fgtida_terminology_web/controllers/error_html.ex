defmodule FgtidaTerminologyWeb.ErrorHTML do
  @moduledoc """
  This module is invoked by your endpoint in case of errors on HTML requests.

  See config/config.exs.
  """
  use FgtidaTerminologyWeb, :html

  # If you want to customize your error pages,
  # uncomment the embed_templates/1 call below
  # and add pages to the error directory:
  #
  #   * lib/fgtida_terminology_web/controllers/error_html/404.html.heex
  #   * lib/fgtida_terminology_web/controllers/error_html/500.html.heex
  #
  # embed_templates "error_html/*"

  # A wrong address is not a dead end: the 404 page links home and sign-in (ISC-295).
  # No script and no inline style, so it holds under the strict CSP without the app layout;
  # the site's own stylesheet gives it the site's look.
  def render("404.html", _assigns) do
    Phoenix.HTML.raw("""
    <!DOCTYPE html>
    <html lang="en">
    <head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Page not found · FG-TIDA Terminology</title><link rel="stylesheet" href="#{~p"/assets/css/app.css"}"></head>
    <body class="mx-auto max-w-xl px-4 py-12 space-y-4">
    <h1 class="text-2xl font-bold">Page not found</h1>
    <p>That page was not found. If you followed a link from an email, it may have picked up a stray character.</p>
    <p><a class="link" href="/">Go to the home page</a> · <a class="link" href="/signin">Sign in</a> · <a class="link" href="/search">Search terms</a></p>
    </body>
    </html>
    """)
  end

  # Every other status keeps the default plain text page, e.g. "500.html" becomes
  # "Internal Server Error".
  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end
end
