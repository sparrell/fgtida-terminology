import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/fgtida_terminology start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if config_env() == :prod do
  # Sign-in codes are mailed over SMTP; every setting comes from the environment.
  config :fgtida_terminology, FgtidaTerminology.Mailer,
    adapter: Swoosh.Adapters.SMTP,
    relay: System.fetch_env!("SMTP_HOST"),
    port: String.to_integer(System.get_env("SMTP_PORT", "587")),
    username: System.fetch_env!("SMTP_USERNAME"),
    password: System.fetch_env!("SMTP_PASSWORD"),
    tls: :always,
    auth: :always,
    # Check the mail server's certificate and name; gen_smtp does not by default (ISC-194).
    tls_options: [
      verify: :verify_peer,
      cacerts: :public_key.cacerts_get(),
      server_name_indication: String.to_charlist(System.fetch_env!("SMTP_HOST")),
      depth: 99,
      customize_hostname_check: [
        match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
      ]
    ]

  config :fgtida_terminology, :mail_from, System.fetch_env!("MAIL_FROM")

  # In production the site reaches GitHub as its GitHub App, never through `gh` (ISC-212).
  # Without both secrets the site runs and only proposing is off (ISC-214).
  config :fgtida_terminology, github_backend: :app

  if id = System.get_env("GITHUB_APP_ID") do
    config :fgtida_terminology, :github_app_id, id
  end

  if key = System.get_env("GITHUB_APP_PRIVATE_KEY") do
    config :fgtida_terminology, :github_app_private_key, key
  end

  # The editor list as a Fly secret, so no personal data is in the image (ISC-204).
  if yaml = System.get_env("FGTIDA_EDITORS_YAML") do
    config :fgtida_terminology, :editors_yaml, yaml
  end
end

# The address on the privacy note (ISC-267). Unset, the page names the maintainer instead.
if contact = System.get_env("PRIVACY_CONTACT") do
  config :fgtida_terminology, :privacy_contact, contact
end

if System.get_env("PHX_SERVER") do
  config :fgtida_terminology, FgtidaTerminologyWeb.Endpoint, server: true
end

config :fgtida_terminology, FgtidaTerminologyWeb.Endpoint,
  http: [port: String.to_integer(System.get_env("PORT", "4000"))]

if config_env() == :dev do
  # Reload browser tabs when matching files change.
  config :fgtida_terminology, FgtidaTerminologyWeb.Endpoint,
    live_reload: [
      web_console_logger: true,
      patterns: [
        # Static assets, except user uploads
        ~r"priv/static/(?!uploads/).*\.(js|css|png|jpeg|jpg|gif|svg)$"E,
        # Gettext translations
        ~r"priv/gettext/.*\.po$"E,
        # Router, Controllers, LiveViews and LiveComponents
        ~r"lib/fgtida_terminology_web/router\.ex$"E,
        ~r"lib/fgtida_terminology_web/(controllers|live|components)/.*\.(ex|heex)$"E
      ]
    ]
end

if config_env() == :prod do
  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  # No default: a missing host would make the app check the wrong origin.
  host = System.fetch_env!("PHX_HOST")

  config :fgtida_terminology, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :fgtida_terminology, FgtidaTerminologyWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://bandit.hexdocs.pm/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0}
    ],
    secret_key_base: secret_key_base

  # TLS ends at Fly's proxy, which holds the Let's Encrypt certificate for PHX_HOST;
  # the app redirects plain HTTP to HTTPS and sends HSTS (`force_ssl` in config/prod.exs).
end
