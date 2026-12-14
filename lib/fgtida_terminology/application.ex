defmodule FgtidaTerminology.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # A malformed editor list secret stops the start, not the first sign-in (ISC-204).
    FgtidaTerminology.Editors.check!()
    # So do GitHub App secrets that cannot work (ISC-214).
    FgtidaTerminology.GitHubApp.check!()
    FgtidaTerminologyWeb.CsrfLog.attach()

    children = [
      FgtidaTerminologyWeb.Telemetry,
      {DNSCluster,
       query: Application.get_env(:fgtida_terminology, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: FgtidaTerminology.PubSub},
      FgtidaTerminology.Auth.Codes,
      FgtidaTerminology.RateLimit,
      FgtidaTerminology.ProposalGuard,
      # Start a worker by calling: FgtidaTerminology.Worker.start_link(arg)
      # {FgtidaTerminology.Worker, arg},
      # Start to serve requests, typically the last entry
      FgtidaTerminologyWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: FgtidaTerminology.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    FgtidaTerminologyWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
