# How this was built with AI

Single Claude Code session, about 20 minutes of active work. I used Claude Opus 4.7 through the Claude Code CLI and delegated the bulkier part (Task 1's RBAC) to a background subagent while I wrote Task 2 in the main session. That's the whole setup — no other AI tools.

Three files here:

- [`01-session-notes.md`](01-session-notes.md) — what I actually asked for, what Claude pushed back on, what I accepted. Written as notes, not a scripted transcript.
- [`02-task1-subagent-brief.md`](02-task1-subagent-brief.md) — the exact prompt I handed to the subagent for the RBAC work, plus its report back. This is the most useful artifact if you want to understand how the RBAC code got shaped — the brief is basically the spec.
- [`03-what-id-do-differently.md`](03-what-id-do-differently.md) — short list of things I'd change on a second pass.

A thing I want to flag: I didn't just take the subagent's output as-is. When it reported back I spot-checked the files against the brief (deps.py, the migration, the tests, the frontend guards, the README). Trust but verify. The notes file covers what I looked at.
