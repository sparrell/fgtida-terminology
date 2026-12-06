defmodule FgtidaTerminologyWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use FgtidaTerminologyWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc "The site version, read from mix.exs at build time."
  def site_version, do: Application.spec(:fgtida_terminology, :vsn) |> to_string()

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://phoenix.hexdocs.pm/scopes.html)"

  attr :wide, :boolean,
    default: false,
    doc: "true when the page lays out its own full-width sections (the home page)"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="navbar tida-header flex-wrap px-4 sm:px-6 lg:px-8 gap-x-2 gap-y-1">
      <div class="flex-1 min-w-0 basis-full sm:basis-0">
        <a href="/" class="flex items-center gap-2 min-w-0 font-semibold text-base sm:text-lg">
          <img
            src="/images/fg-tida-logo.png"
            alt=""
            width="28"
            height="28"
            class="shrink-0 rounded bg-white"
          />
          <span id="title-short" class="whitespace-nowrap lg:hidden">FG-TIDA</span><span
            id="title-full"
            class="hidden lg:inline whitespace-nowrap"
          >FG-TIDA Terminology</span>
        </a>
      </div>
      <nav class="flex-none flex items-center gap-0 sm:gap-3">
        <a href="/search" class="btn btn-ghost btn-sm px-1 text-xs sm:px-2 sm:text-sm">Search</a>
        <a href="/bibliography" class="btn btn-ghost btn-sm px-1 text-xs sm:px-2 sm:text-sm">Bibliography</a>
        <a href="/howto" class="btn btn-ghost btn-sm px-1 text-xs sm:px-2 sm:text-sm">How-to</a>
        <a href="/propose" class="btn btn-ghost btn-sm px-1 text-xs sm:px-2 sm:text-sm">
          <span class="lg:hidden">Contribute</span><span class="hidden lg:inline">Contribute term[src]:definition</span>
        </a>
        <div class="hidden sm:block"><.theme_toggle /></div>
      </nav>
    </header>

    <main :if={@wide}>{render_slot(@inner_block)}</main>
    <main :if={!@wide} class="px-4 py-6 sm:px-6 lg:px-8">
      <div class="mx-auto max-w-4xl space-y-6">
        {render_slot(@inner_block)}
      </div>
    </main>

    <footer class="tida-footer px-4 py-6 sm:px-6 lg:px-8 text-xs">
      <div class={["mx-auto", if(@wide, do: "max-w-6xl", else: "max-w-4xl")]}>
        Candidate definitions, kept in git; WG0 decides which ones FG-TIDA uses.
        · <a href="/about" class="link">About</a>
        · <a id="site-version" href="/howto/versioning" class="link">v{site_version()}</a>
      </div>
    </footer>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 text-base-content rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 [[data-theme-source=system]_&]:!left-0 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
