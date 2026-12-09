# Work log

Record the decisions that shaped your solution, and why you made them. Pick real choices you had to weigh, not every small step. Judges and reviewers read this alongside your code, demo and agent files.

Keep it short: a few lines per field is enough. Don't put your name or other personal details in this file.

## Linking decisions to your git history

Every decision must be traceable in your commits. Follow these three rules:

1. **Give each decision an ID**: `D1`, `D2`, `D3`, and so on, in the order you make them.
2. **Log it when you make it.** Add the entry to this file in the same commit as the first code that carries the decision out, or in an earlier commit. Don't write the log at the end.
3. **Tag every commit that carries the decision out** with a trailer on the last line of the commit message:

   ```
   Add retry wrapper for outbound HTTP calls

   Decision: D4
   ```

   A commit that carries out more than one decision gets one trailer line per decision.

Don't squash, rebase or force-push your history, because that removes the link between this log and your code.

Check your links before you submit:

```
git log --grep="Decision: D4" --oneline
git log --oneline -- .worklog/README.md
```

The first command should list the commits for that decision. The second should show this file growing over the five days, not appearing in one commit at the end.

## About your build

| | |
|---|---|
| Stack you built in | Elixir (Phoenix 1.8 LiveView, Ecto + SQLite) |
| Interface (API, CLI, UI, other) | Web UI (Phoenix LiveView) |
| Coding agent(s) and model(s) | Claude Code, Claude Opus 5.5 |
| LLM used in the agent feature | Claude Opus 5.5 (`claude-opus-5-5`) via the Anthropic Messages API, called with Req (see D7) |
| Extensions built, if any | Custom skills beyond the skill graph: a learner can add a skill the graph lacks (like Elixir), and it works in goals, gaps and paths like any other (shown at 0:35 in the video) |

## Decisions

### D1. Build in Elixir rather than Rust

- **When:** day 5
- **Area:** architecture
- **Context:** My distance is "far", so the only allowed stacks are Rust and Elixir. My background is Flutter/Dart and JavaScript, and I started late, with about 12 hours left before the deadline.
- **Options considered:** Rust (Axum, SQLx, server-rendered templates); Elixir (Phoenix LiveView, Ecto).
- **Choice:** Elixir with Phoenix LiveView.
- **Why:** LiveView gives an interactive UI with almost no JavaScript, and its state → re-render model is close to Flutter's, so the demo UI is cheap. The Phoenix generators produce idiomatic structure (contexts, schemas, tests), which matters because idiomatic code is judged. OTP makes the "LLM call fails" case natural to handle (timeouts, supervised tasks, `{:ok, _}`/`{:error, _}` with fallbacks). Trade-off: I accept learning a new runtime and functional style overnight, and I give up Rust's compiler as a safety net.
- **Agent's role:** I asked Claude Code to read the starter repo and my hackathon dashboard and propose a plan. It compared Rust and Elixir for UI cost, idiomatic scoring and LLM failure handling and recommended Elixir; I agreed.
- **Commits:** `a3fcd51`
- **Looking back:** It paid off. LiveView made the screens quick to build, and supervised tasks with `start_async` made the coach's timeouts and fallbacks straightforward. The cost was small idiom traps I wouldn't hit in Dart: Ecto turns a blank field into `nil`, which crashed `String.trim/1` (`4caa2e0`), and colocated hook names only expand in literal attributes (`721d65d`). I would choose Elixir again.

---

### D2. Phoenix 1.8 generator with SQLite, no mailer or dashboard

- **When:** day 5
- **Area:** tooling, data
- **Context:** I need a working, idiomatic Phoenix app quickly, that a reviewer can run locally with no extra services.
- **Options considered:** PostgreSQL (Phoenix default) vs SQLite; a bare Mix project with Plug vs the full Phoenix generator.
- **Choice:** `mix phx.new --database sqlite3 --no-mailer --no-dashboard --no-gettext`, with the challenge files under `priv/skills.json` and `docs/`.
- **Why:** SQLite means `mix setup` is enough to run the app, with no database server. The full generator gives LiveView, core components, tests and the Phoenix `AGENTS.md` usage rules for the coding agent. Mailer, LiveDashboard and Gettext are not needed for the five capabilities. Trade-off: SQLite has weaker concurrency than Postgres, which doesn't matter for a single-user local service.
- **Agent's role:** Claude Code installed Elixir and the Phoenix generator and ran it. I chose to keep the generated `AGENTS.md` and added a project `CLAUDE.md` that includes it, plus the hackathon rules (no secrets, decision trailers, no history rewrites).
- **Commits:** `a3fcd51`
- **Looking back:** `mix setup` really is the whole install, which keeps the README short. Two lessons: the test database must stay unseeded (running `ecto.reset` in the test env broke the import tests), and a hand-named migration timestamp sorted before the earlier ones until I renamed it. The generated `AGENTS.md` rules caught several mistakes before they reached the browser.

---

### D3. Store the skill graph in the database, with custom skills

- **When:** day 5
- **Area:** data
- **Context:** The graph in `skills.json` has no Rust, Elixir or Go frameworks, but goals like "learn Elixir" are the point of the challenge. Users also need to add skills that the graph lacks.
- **Options considered:** load the JSON into a compile-time module and keep custom skills elsewhere; import the JSON into a `skills` table where custom skills live next to graph skills.
- **Choice:** a `skills` table. Graph skills keep their JSON ids; custom skills get the next free id and `custom: true`. A pure `Skills.Graph` struct does ancestor walks and prerequisite ordering in memory.
- **Why:** profiles, goals and path steps can all reference one table with real foreign keys, and custom skills behave exactly like graph skills. The import is idempotent and rejects bad entries or unknown parents. Trade-off: the graph must be seeded (`mix setup` does it) and test cases import it explicitly.
- **Agent's role:** Claude Code proposed the design and wrote the schema, import and tests. I checked that the import uses the starter file unchanged.
- **Commits:** `3c234f9`
- **Looking back:** Right call. Custom skills go through the same gap and path code as graph skills, with no special cases. The weak spot is the graph itself: it has no Elixir or Rust at all, so a goal like "learn Elixir" starts from a single custom skill, and the gap stays small unless the learner or the coach adds skills.

---

### D4. Persist goal requirements per profile; derive them from the graph first

- **When:** day 5
- **Area:** architecture, data
- **Context:** Gap analysis must start from the skill graph, but users must be able to add or remove skills, and goals can be a role, a new stack or a free-text project.
- **Options considered:** compute the gap on the fly from the goal every time; store each profile's required skills with where they came from.
- **Choice:** a `goal_requirements` table with a `source` (`goal`, `prerequisite`, `manual`, `agent`) and an `excluded` flag. A pure `Goals` module turns a goal into requirements: role templates (names checked against the graph by a test), a stack skill, or skills mentioned in project text. Graph ancestors become level-2 prerequisites. A pure `Gaps.Analysis` computes the gap, prerequisites first.
- **Why:** the user's edits survive a goal change (manual rows stay, removed skills stay removed), and the gap is explainable ("Node.js is a prerequisite of Next.js"). This rule-based path is also the fallback when the LLM is down; the LLM will add requirements with `source: agent` rather than replace this logic. Trade-off: project goals only find skills named in the text until the LLM is added.
- **Agent's role:** Claude Code designed the requirement model and wrote the modules and tests. I set the goal types (role, stack, project) from the challenge brief.
- **Commits:** `a0dfc9e`
- **Looking back:** This is what makes the demo's "remove TypeScript, then restore it" work: the removal survives rebuilds and comes back cleanly. Keeping the source on each row also gave the gap screen its "goal", "prerequisite" and "added by you" badges for free. Project goals are still weak without the LLM, since the rules only find skills named in the text.

---

### D5. Rebuild paths from the gap, never touching finished steps

- **When:** day 5
- **Area:** architecture
- **Context:** The progress check must say when a step is done, what comes next, and what happens when the path changes (goal edited, skill removed, skill learned elsewhere).
- **Options considered:** regenerate the whole path on every change; patch the path by hand per event; rebuild pending steps from the current gap and diff them against the old ones.
- **Choice:** one step per gap skill, in gap order. `Paths.rebuild_path/1` keeps done steps, deletes pending steps whose skill left the gap, updates kept ones, inserts new ones, and returns `added`, `removed`, `moved` and `kept` by name. Completing a step raises the learner's skill level, so profile, gap and path stay consistent.
- **Why:** one rebuild function covers every kind of change, and its diff is exactly what the UI needs to explain the change. Kept steps keep their text, so LLM-written content is not thrown away by a reorder. Planning and diffing are pure (`Paths.Planner`) and unit-tested. Trade-off: one step per skill is coarse; a skill that needs a big jump is a single long step.
- **Agent's role:** Claude Code wrote the planner, the rebuild and the tests. I chose that finishing a step should update the profile's skill level.
- **Commits:** `e201560`
- **Looking back:** It held up. Restoring a skill keeps finished steps done and slots the new step in at the right place, and the diff is exactly what the screen shows. One step per skill is still coarse: a jump from nothing to Advanced is one long step. Splitting big jumps into levels would be the next change.

---

### D6. Three LiveView screens over one use-case module

- **When:** day 5
- **Area:** interface, architecture
- **Context:** The demo has to show all five capabilities in under three minutes, and every edit (skills, goal, gap) must keep the path in sync and explain what changed.
- **Options considered:** one big LiveView with tabs in assigns; one LiveView per screen calling the contexts directly; one LiveView per screen calling a small use-case module.
- **Choice:** `ProfileLive.Index`, `ProfileLive.Show` (skills and goal), `GapLive` and `PathLive`, each thin, all calling `Pathfinder.Learning`. Every `Learning` function changes one thing, rebuilds the path and returns the path diff, which a shared `path_changes` component shows.
- **Why:** "change something, rebuild, report the diff" lives in one place instead of in three LiveViews, and the LLM coach can plug into the same functions later. Separate LiveViews keep each screen small and give each its own URL for the video. Collections use streams, as the Phoenix 1.8 guidelines require. Trade-off: some reloading of data after each event instead of fine-grained updates, which is fine at this size.
- **Agent's role:** Claude Code built the screens and LiveView tests, then clicked through the flow in a browser (create learner, add skill, set role goal, remove a skill, finish a step) to check it.
- **Commits:** `f08f79f`
- **Looking back:** Routing every change through `Learning` meant the coach plugged into the same functions with no new plumbing. Most bugs were in forms, not logic: the skill form lost typed values on an add (`bdbf096`), the goal target showed an error before it was used, and pop-ups covered the header and the gap's Add button (`892a4b9`, `721d65d`). The LiveView tests passed through all of these; clicking through in a real browser is what found them.

---

### D7. LLM coach with a rule-based fallback for every feature

- **When:** day 5
- **Area:** agent feature, reliability
- **Context:** The agent feature is judged when the LLM call fails too. Elixir has no official Anthropic SDK, and a slow call must never freeze a screen.
- **Options considered:** a community Elixir SDK; raw HTTP with Req; one free-text "chat with your coach" box; several narrow features that each return validated JSON.
- **Choice:** four narrow features in `Pathfinder.Coach`: read skills from a bio, suggest extra skills for a goal, rewrite a step for this learner with a check question, and grade the learner's answer. Each asks for JSON that matches a schema (structured outputs), runs in a supervised task with a hard deadline, retries transient errors (429, 5xx, 529) twice, checks the output against the skill graph (unknown skills dropped, levels clamped), and falls back to the rules: keyword matching, the graph-only gap, the standard step text, and self-marking. A `Coach.Result` says whether the coach or the fallback answered and why, and every screen shows it. A header switch (or `LLM_FORCE_FAIL=1`) simulates an outage live.
- **Why:** narrow features have outputs that can be checked, so a bad answer is caught instead of shown, and each has an obvious fallback. Raw HTTP through Req is what the Phoenix guidelines prefer and keeps the client to one small module; tests stub it with `Req.Test`, so the real request and error handling run in tests. Supervised tasks and `start_async` are the OTP way to keep a slow call away from the LiveView. Trade-off: no conversation with the coach, and grading by an LLM can be wrong, so a failed grade only gives feedback and the learner can still mark the step done.
- **Agent's role:** Claude Code read the Claude API reference, wrote the client, the four features, the screens and the tests with a stubbed API, and checked the outage path in the browser.
- **Commits:** `bdbf096`
- **Looking back:** The fallback side is solid: every feature degrades, says why, and the header switch shows it live. But I chose not to buy API credits, so the LLM side has only run against `Req.Test` stubs, never the live API, and the demo shows the fallback only. The rule-based import is crude too: the word "mobile" in a bio adds a "Mobile" skill. With more time I'd test against the real API and log each call's source and latency.

---

## Anything else

I started building on the last day, so this log covers one long session rather than five days. Decisions are logged when they are made, not reconstructed at the end.
