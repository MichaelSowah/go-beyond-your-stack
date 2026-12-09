# Session logs

The whole build ran in one Claude Code session (Claude Opus 5.5), from reading the starter repo to
the submission. Two copies of it are here:

- [`session-1.md`](session-1.md): a readable transcript. Tool results are folded under "Result".
- [`session-1.jsonl`](session-1.jsonl): the same messages, one per line, for tools.

Both were made from Claude Code's raw log with [`scripts/clean_session_log.exs`](../../scripts/clean_session_log.exs):

- **Kept:** every prompt, every reply, and every tool call with its input. Results are shortened to 1,500 characters.
- **Dropped:** harness metadata (account, organization and request ids), injected context, the model's
  thinking, and images.
- **Redacted:** local paths, the user name, the author's name and email, the host name, other
  project names, and ids.
- **Removed:**
  - pages read from the author's personal Proxify profile and dashboard;
  - two replies that summarised that profile;
  - the output of commands that read the log itself while it was being cleaned.

Placeholders like `[redacted]`, `[id]` and `[removed: …]` mark each change.
