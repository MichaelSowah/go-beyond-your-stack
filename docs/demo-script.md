# Demo video script (3 minutes max)

Rehearsed against the running app: the numbers below are what the screens showed in the dry run.
The coach runs without an API key, so every coach result is the rule-based fallback, and the
script says so on screen.

## Before you record

1. Start from a clean database (this deletes the test learners):
   `mix ecto.reset`, then `mix phx.server` with **no** `ANTHROPIC_API_KEY` and `LLM_FORCE_FAIL` unset.
2. Use a desktop browser window at least 1280 px wide, zoomed to 110–125% so text reads on video.
3. Have the bio ready to paste:
   > Six years building apps with Flutter and Dart. I write JavaScript for small web tools, use Git every day and ship with Docker.
4. Check the header pill says **Coach: no API key** (not "offline").
5. Info pop-ups close by themselves after 6 seconds. Wait for them rather than clicking through.

## Script

| Time | Screen and action | Voice-over |
|---|---|---|
| 0:00–0:15 | **Learners** page. | "I'm a Flutter and Dart developer. My hackathon distance was Far, so I built this in Elixir: Phoenix LiveView with Ecto and SQLite. Pathfinder turns where you are and where you want to go into a learning path." |
| 0:15–0:35 | Name **Alex Morgan**, paste the bio, **Create learner**. On the profile, click **Import my skills with the coach**. The notice reads "Coach unavailable (no ANTHROPIC_API_KEY is set), so this uses the built-in rules" and adds Flutter, Dart, JavaScript, Git and Docker. | "First, the skill profile. The coach reads the bio. There's no API key in this recording, so the rule-based fallback did the import, and the screen says so." |
| 0:35–0:50 | In **Skills you have**: type **Elixir**, pick **2 · Beginner**, years **0**, **Add or update skill**. It appears with a **custom** badge and "New to it", and the form resets. | "Each skill has a level and years of experience. Elixir isn't in the skill graph, so it's added as a custom skill: that's my extension, and it's what lets a goal like 'learn Elixir' work." |
| 0:50–1:00 | **Your goal**: **A role**, then **Backend developer (Node.js)**, then **Save goal and find my gap**. | "My goal: a Node.js backend role." |
| 1:00–1:20 | **Gap** screen. Point at the stats: **11** skills needed, **10** missing, about **240** hours. Point at the **goal** and **prerequisite** badges, and Docker's green tick. | "Gap analysis starts from skills.json. The role lists its skills, and their parent skills come in as prerequisites: API before REST API, SQL before PostgreSQL. Docker is already covered." |
| 1:20–1:40 | **Remove** on TypeScript: missing drops to **9**, and the box says "Your path changed". Then **Add a skill to this goal**: **GraphQL**, **2 · Beginner**, **Add**. It shows "+ GraphQL" and the "added by you" badge. | "I can remove skills I don't want and add ones I do. Every change rebuilds the path and says what changed." |
| 1:40–2:00 | Click **See path →**. **0 of 10 steps**, about **224** hours. Scroll the steps: JavaScript, Node.js, Express.js, API, REST API, SQL, PostgreSQL… Show **Next up** with **Done when** and **Check yourself**. | "The learning path orders the steps so parents come before children, with hours per step and a clear 'done when'." |
| 2:00–2:15 | Click **Mark as done**. The pop-up says "Done: JavaScript is now Intermediate. Next: Learn Node.js to Advanced." Progress shows **1 of 10**, about **208** hours. | "Progress: finishing a step raises my skill level and tells me what's next." |
| 2:15–2:30 | **Gap** tab, **Restore** TypeScript: "+ TypeScript". Back on the **Path** tab: **1 of 11**, JavaScript still done, TypeScript inserted as step 2. | "If the path changes, finished work is kept and only the new step is slotted in." |
| 2:30–2:55 | Click the header pill: it turns to **Coach offline (simulated)**. Click **Personalise with the coach**: the notice says the simulated outage is on and the step stays the standard version. Click the pill again to end the outage. | "The agent feature: with a key, these buttons call Claude to read bios, suggest skills, rewrite steps and grade answers. Every call has a deadline and retries, and its output is checked against the skill graph. If any of that fails, like this simulated outage, the app uses the rules and tells the learner why." |
| 2:55–3:00 | Back on the **Path** screen. | "The code, the decision log and the agent logs are in the repo. Thanks." |

## If you run long

- Shorten the Elixir voice-over to "Elixir isn't in the graph, so it's added as a custom skill." Don't cut the step: it shows the extension.
- Shorten the gap voice-over to the prerequisite sentence.
- Do not cut 2:15–2:30 (the path change) or 2:30–2:55 (the failure): they are scored.

## Recorded version (captions, no voice-over)

The submitted video is silent, with on-screen captions instead of a voice-over. The organisers
confirmed that a voice-over is not required. A Playwright script drove the real app through the steps
above on a freshly reset database, with no API key, and recorded it at 1280×720 (2:29). These are the captions:

| Time | Caption |
|---|---|
| 0:00 | Turns your skills and a goal into an ordered learning path. Built in Elixir (Phoenix LiveView, Ecto, SQLite): a "far" stack for a Flutter developer. |
| 0:09 | **1 · Skill profile.** Create a learner with a short bio. |
| 0:19 | The coach reads skills from the bio. There is no API key in this recording, so the rule-based fallback did it, and the screen says so. |
| 0:28 | Each skill has a level (1–5) and years. Elixir is not in the skill graph, so it is added as a custom skill: the extension. |
| 0:42 | The goal can be a role, a new stack or a project. Here: a Node.js backend role. |
| 0:48 | **2 · Gap analysis.** Starts from skills.json: the role's skills, plus their parent skills as prerequisites (API before REST API, SQL before PostgreSQL). |
| 0:58 | Docker is already covered. The learner can remove skills they do not want... |
| 1:05 | ...and add skills to the goal. Every change rebuilds the path and lists what changed. |
| 1:20 | **3 · Learning path.** Ordered steps, parents before children, each with hours, a "done when" line and a check question. |
| 1:33 | **4 · Progress check.** Mark the step done: the skill level goes up and the next step is named. |
| 1:41 | Now the path changes: restore TypeScript on the Gap page... |
| 1:50 | ...finished steps stay done, and TypeScript slots in as step 2. |
| 1:57 | **5 · Agent feature.** With an API key, Claude reads bios, suggests skills, rewrites steps and grades answers. Every call has a deadline and retries, and its output is checked against the skill graph. |
| 2:08 | Simulate an LLM outage from the header... |
| 2:12 | ...and ask the coach to personalise this step: it falls back to the rules and tells the learner why. |
| 2:23 | The code, the decision log and the cleaned agent session logs are in the repository. Thanks for watching! |
