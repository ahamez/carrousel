import Config

# We don't run a server during test. If one is required,
# you can enable the server option below.
test_port = String.to_integer(System.get_env("CARROUSEL_PORT") || "4002")

config :carrousel, CarrouselWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: test_port],
  secret_key_base: "KuvU6O4c4Cl9wzEGh0mG7GCtvx+BOSniIgQ/eMOT6V4xRnBk2r3hTAAf1jrjtwqa",
  server: true

# Print only warnings and errors during test
config :logger, level: :warning

config :logger, :console,
  metadata: [
    :event,
    :reason,
    :saved_count,
    :dup_count,
    :skipped,
    :entries_count,
    :entries,
    :too_large,
    :not_accepted,
    :other,
    :existing,
    :normalized,
    :index_count
  ]

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Mark test mode for runtime checks in live code without depending on Mix
config :carrousel, test_mode: true

# Wallaby E2E config
config :wallaby,
  otp_app: :carrousel,
  screenshot_on_failure: false,
  base_url: "http://localhost:#{test_port}",
  driver: Wallaby.Chrome
