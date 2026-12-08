# Pathfinder

**Build a learning path into an unfamiliar stack.** Pathfinder stores a developer's skill profile and
goal, finds the skills missing for that goal from a skill graph, orders them into a learning path,
tracks progress, and uses an LLM coach that falls back to rule-based results when the LLM is unavailable.

Built for the Proxify hackathon challenge *Go beyond your stack* (brief: [docs/CHALLENGE.md](docs/CHALLENGE.md)).

## Stack

**Elixir**: Phoenix 1.8 LiveView, Ecto with SQLite, Req for HTTP, ExUnit for tests.

## Run it locally

Requirements: Elixir 1.18+ and Erlang/OTP 27+ (on macOS: `brew install elixir`).

```bash
mix setup
cp .env.example .env    # optional: add ANTHROPIC_API_KEY to enable the LLM coach
set -a; source .env; set +a
mix phx.server
```

Open http://localhost:4000. Without an API key, or with `LLM_FORCE_FAIL=1`, the app runs on its
rule-based fallback and says so on screen.

Run the tests with `mix test`.

## Repository guide

- `priv/skills.json`: the challenge's skill graph (from the starter kit)
- `.worklog/README.md`: decision log
- `CLAUDE.md`, `AGENTS.md`: coding agent configuration
