defmodule FgtidaTerminologyWeb.Router do
  use FgtidaTerminologyWeb, :router

  # Strict CSP: no inline script, nothing loaded from other origins, no framing.
  @csp "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; font-src 'self'; connect-src 'self'; frame-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'; object-src 'none'"

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {FgtidaTerminologyWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers, %{"content-security-policy" => @csp}
    plug FgtidaTerminologyWeb.CurrentEditor
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", FgtidaTerminologyWeb do
    pipe_through :browser

    get "/", HomeController, :show
    live "/search", SearchLive
    get "/terms/:slug", TermController, :show
    get "/bibliography", TermController, :bibliography
    get "/howto", HowtoController, :index
    get "/about", AboutController, :show
    get "/about/cits", AboutController, :cits
    get "/caits", AboutController, :caits
    get "/signin", SigninController, :new
    post "/signin", SigninController, :request
    post "/signin/code", SigninController, :verify
    get "/propose", ProposeController, :new
    post "/propose", ProposeController, :create
    delete "/signout", SigninController, :delete
    get "/howto/:slug", HowtoController, :show
  end

  # Other scopes may use custom stacks.
  # scope "/api", FgtidaTerminologyWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard in development
  if Application.compile_env(:fgtida_terminology, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: FgtidaTerminologyWeb.Telemetry
    end

    # Local mail, dev only: the sign-in code email lands here instead of being sent.
    scope "/dev" do
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
