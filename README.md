# Pathfinder

**Build a learning path into an unfamiliar stack.** Pathfinder stores a developer's skill profile and
goal, finds the skills missing for that goal from a skill graph, orders them into a learning path,
tracks progress, and uses an LLM coach that falls back to rule-based results when the LLM is unavailable.

Built for the Proxify hackathon challenge *Go beyond your stack* (brief: [docs/CHALLENGE.md](docs/CHALLENGE.md)).

## Stack

**Elixir**: Phoenix 1.8 LiveView, Ecto with SQLite, Req for HTTP, ExUnit for tests.
The interface is a web UI. My home stack is Flutter and Dart, so this is my "far" stack.

## Run it locally

Requirements: Elixir 1.17+ with Erlang/OTP (on macOS: `brew install elixir`). No database server is
needed: SQLite is a file, and `mix setup` creates it and imports the skill graph.

```bash
mix setup
mix phx.server
```

Open http://localhost:4000.

That's all you need. Without an API key the coach uses its rule-based fallback, and every screen says
so. To turn the LLM coach on, put a key in your environment:

```bash
cp .env.example .env    # then add your ANTHROPIC_API_KEY to .env (it is gitignored)
set -a; source .env; set +a
mix phx.server
```

| Variable | Effect |
|---|---|
| `ANTHROPIC_API_KEY` | Turns the LLM coach on. Read only in `config/runtime.exs`; never stored. |
| `ANTHROPIC_MODEL` | Optional. Defaults to `claude-opus-5-5`. |
| `LLM_FORCE_FAIL=1` | Simulates an LLM outage from startup. The **Coach** switch in the header does the same while the app runs. |

To start again with no learners: `mix ecto.reset`.

## Try it

[docs/demo-script.md](docs/demo-script.md) is the script of the demo video: a bio to paste and the
clicks in order, with the numbers each screen shows. It takes about three minutes and needs no API key.

## The five capabilities

| Capability | Where | What it does |
|---|---|---|
| Skill profile | Learner page | Skills with a level (1 to 5) and years of experience, a short bio, and one goal: a role, a new stack or a free-text project. Skills missing from the graph can be added as custom skills. |
| Gap analysis | Gap page | Starts from [`priv/skills.json`](priv/skills.json): the goal's skills, plus their parent skills as prerequisites. Shows what is covered, what is missing and why each skill is there. The learner can remove a skill, restore it, or add one. |
| Learning path | Path page | One step per missing skill, parents before children, each with hours, details, a "done when" line and a check question. |
| Progress check | Path page | Marking a step done raises the learner's level for that skill and names the next step. Any change to skills, goal or gap rebuilds the path, keeps finished steps, and lists what was added, removed or moved. |
| Agent feature | All three pages | The coach (below). |

### The coach, and what happens when the LLM fails

The coach has four narrow features. Each one has a rule-based fallback:

| Feature | With the LLM | Fallback |
|---|---|---|
| Import skills from the bio | Reads levels and years from free text | Matches skill names from the graph |
| Suggest skills for the goal | Up to five extra skills for this learner | The gap from the graph alone |
| Personalise a step | Rewrites the step and its check question for this learner | The standard step text |
| Check my answer | Grades the learner's answer to the check question | The learner marks the step done themselves |

Every call:

- asks for JSON that matches a schema;
- runs in a supervised task with a hard deadline, so a slow call never freezes the page;
- retries rate limits and server errors twice;
- is checked against the skill graph (unknown skills are dropped, levels are clamped), so a bad
  answer is caught instead of shown;
- falls back to the rules on any error, and the screen says which one answered and why.

The header switch simulates an outage live, so the failure path can be shown without unplugging anything.

## Tests

```bash
mix test         # 89 tests; the coach tests stub the Anthropic API, so no key is needed
mix precommit    # warnings as errors, format, tests
```

## How it is built

Business logic lives in contexts and pure modules; LiveViews only handle events and assigns.

- `Pathfinder.Skills`: the skill graph in a `skills` table, imported from `priv/skills.json`, with custom skills next to it. `Skills.Graph` does ancestor walks and ordering in memory.
- `Pathfinder.Profiles`: learners, their skills and their goal.
- `Pathfinder.Goals` and `Pathfinder.Gaps`: turn a goal into requirements, then compute the gap (pure functions).
- `Pathfinder.Paths`: builds and rebuilds the path; `Paths.Planner` orders steps and diffs old against new.
- `Pathfinder.Coach`: the four LLM features, the Anthropic client (`Coach.Anthropic`, over Req) and the fallbacks.
- `Pathfinder.Learning`: the use cases the screens call. Each one changes one thing, rebuilds the path and returns what changed.
- `PathfinderWeb`: four LiveViews (learners, profile, gap, path). Coach calls run with `start_async`.

## Repository guide

- [`.worklog/README.md`](.worklog/README.md): the decision log. Each decision (`D1`, `D2`, …) is linked to its commits with a `Decision:` trailer.
- [`CLAUDE.md`](CLAUDE.md) and [`AGENTS.md`](AGENTS.md): the coding agent's configuration. `CLAUDE.md` holds the project rules (no secrets, decision trailers, no history rewrites); `AGENTS.md` is the Phoenix usage guide from the generator.
- [`.worklog/sessions/`](.worklog/sessions): the Claude Code session log, cleaned of personal data by [`scripts/clean_session_log.exs`](scripts/clean_session_log.exs).
- [`docs/`](docs): the challenge brief, the stack tiers table and the demo script.
- [`priv/skills.json`](priv/skills.json): the challenge's skill graph, unchanged from the starter kit.

Built with Claude Code (Claude Opus 5.5). How the agent was used for each decision is in the decision log.
