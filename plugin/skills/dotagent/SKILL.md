---
name: dotagent
description: "Entry point for /dotagent and /dotagent:ship. Handles tasks (small edits or full verified loops), status, continue, setup, review, and workflow without hallucinating requirements."
argument-hint: "<task> | continue | status | setup | review | workflow"
---
Resolve `RUN`: use `${CLAUDE_SKILL_DIR}/../../hooks/run.sh` if expanded; otherwise use `run_sh=` from the `[dotagent]` start line, `.dotagent/run.sh`, or the installed plugin's `hooks/run.sh`.

- No arguments, or `status`: run `sh "$RUN" state`. Reply with the capsule and one line `next:` naming `/dotagent:ship <task>`, `continue`, `/dotagent:workflow`, or `/dotagent:setup`. If `run=stopped`, add one line: say `continue` to resume from the recorded reason.
- `continue` (any wording): invoke the `ship` skill (or follow `ship/SKILL.md`) with the user's words unchanged. It resumes from state on disk, not memory.
- `stop` or `pause`: if a run is active, write `## stopped` with `reason: needs-human`, one line of what is in flight, and the next action. Run `sh "$RUN" stop needs-human "paused by the user"`, then reply with the capsule and `next:`.
- `setup`, `review ...`, `workflow ...`: route to the matching sibling skill (`setup`, `review`, or `workflow`).
- Anything else is a task: invoke the `ship` skill with the user's words unchanged. Never guess unstated requirements or unverified paths; clarify open branches before coding, and verify every claim against real output.
