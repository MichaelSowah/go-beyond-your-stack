# Pathfinder: agent instructions

Learning-path service built for the Proxify "Go beyond your stack" hackathon.
Stack: **Elixir + Phoenix 1.8 LiveView + Ecto/SQLite**. This is a "far" stack for the author,
so prefer clear, idiomatic Elixir over clever code, and explain non-obvious OTP choices in comments.

@AGENTS.md

## The challenge (see docs/CHALLENGE.md)

Five core capabilities, all must be demoable on screen:

1. **Skill profile**: skills, level, years of experience, and a goal (role, project or new stack).
2. **Gap analysis**: missing skills for the goal, starting from the skill graph in `priv/skills.json`
   (flat list with `parent_id`); the user can add or remove skills.
3. **Learning path**: ordered steps to cover the gap (parents before children).
4. **Progress check**: marks a step done, says what comes next, and what changes when the path changes.
5. **Agent feature**: LLM features that degrade gracefully when the LLM call fails.

## Architecture

- `Pathfinder.Skills`: the skill graph, loaded from `priv/skills.json`. Pure lookups (parents, ancestors).
- `Pathfinder.Profiles`: Ecto schemas and context for users, user skills and goals.
- `Pathfinder.Gaps`: pure functions computing the gap for a goal.
- `Pathfinder.Paths`: building and rebuilding a path; rebuild keeps completed steps and returns a diff.
- `Pathfinder.Coach`: LLM features behind a behaviour (`Pathfinder.Coach.LLM`), with a real
  Anthropic client (Req) and a rule-based fallback. Every LLM call has a timeout, retries,
  output validation against the skill graph, and a fallback. `LLM_FORCE_FAIL=1` simulates an outage.
- `PathfinderWeb`: LiveViews for profile, gap and path.

Keep business logic in contexts and pure modules; LiveViews only handle events and assigns.
Return `{:ok, value}` / `{:error, reason}` and use `with` for pipelines that can fail.

## Hackathon rules the agent must follow

- **Never keep a secret.** No keys, tokens or `.env` values in code, tests, logs, fixtures or the DB.
  Secrets come only from environment variables read in `config/runtime.exs`.
- **Decision log:** `.worklog/README.md`. Each real decision gets an ID (`D1`, `D2`, ...). Add the
  entry in the same commit as the first code that carries it out, or earlier.
- **Commit trailers:** every commit that carries out a decision ends with `Decision: Dn` on its own
  line (one line per decision). Put them in ONE final paragraph with no blank lines, so the decision is
  the last line and `git log --format='%(trailers:key=Decision)'` parses it.
- **No `Co-Authored-By:` line** (or any other attribution trailer) on commits. The author's choice;
  agent use is documented in the decision log and session logs instead.
- After committing, add the short hash to that decision's **Commits** field in the log.
- **Never squash, rebase, amend or force-push.** History must stay as it is.
- No client code or client data, and no personal data, in the repo, examples or seeds.

## Commands

- `mix setup`: install deps, create and migrate the DB, build assets
- `mix phx.server`: run on http://localhost:4000
- `mix test`: run the tests
- `mix precommit`: compile with warnings as errors, format, test. Run before every commit.
