import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :pathfinder, Pathfinder.Repo,
  database: Path.expand("../pathfinder_test.db", __DIR__),
  pool_size: 5,
  pool: Ecto.Adapters.SQL.Sandbox

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :pathfinder, PathfinderWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "deZZqLaLhkYdvERczU1tQ0hr/WhdCf1WElLRu0cRgRXAM1+G+NcL9zVraWKsl+5q",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

# The coach talks to a Req.Test stub instead of the real API. Retries are off so
# failure tests are fast; the retry predicate is unit-tested separately.
config :pathfinder, Pathfinder.Coach,
  api_key: "test-key",
  deadline: 2_000,
  req_options: [plug: {Req.Test, Pathfinder.Coach.Anthropic}, retry: false]
