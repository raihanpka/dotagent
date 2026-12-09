---
name: ship
description: "Run a task as one loop: a checkable finish, one verified unit at a time, real-artifact proof, fresh review, fan-out, production watch, and stop reason. continue resumes."
argument-hint: "<task> | continue"
---
# dotagent ship

Usage: `/dotagent:ship <task>` or `/dotagent <task>`. With no task, or when the user only says `continue` (any wording), resume from
state. The task can carry pasted requirements.

- One path for every task. If the whole diff fits one sentence there is no plan: change, verify, commit, open the PR.
- A run is a loop, not a line: **goal -> plan -> one unit -> verify -> prove -> review -> ship -> next unit -> finish**. A failed check
  goes back to the unit. Two tries on one hypothesis, then a pivot.
- A stop is a feature: every stop names one reason, writes it down, and ends with a `next:` line. Never retry the same unit silently.
`SKILL` is `${CLAUDE_SKILL_DIR}`. `RUN` is `$SKILL/../../hooks/run.sh` (if unexpanded, use `run_sh=` from `[dotagent]`, `.dotagent/run.sh`, or the plugin's `hooks/run.sh`; on Windows without `sh`, run `python`/`py -3` on `guard.py`). `.dotagent/runs.log` records verbose human-readable tracker lines automatically.

- Read a reference only when you reach that step, so a small task never loads the rest:
  - `$SKILL/references/loop.md` before the first unit: the loop, the stop table, the context budget, how to decide.
  - `$SKILL/references/verify.md` before a behavior change: the proof ladder, the feature map, formal verification.
  - `$SKILL/references/plan.md` before you plan: the read-only plan and the TODO layout.
  - `$SKILL/references/merge.md` before you push, open a PR, or merge.
  - `$SKILL/references/fanout.md` before a wide verification, a competing design, or an adversarial pass.
  - `$SKILL/references/production.md` before a PR with a `release:` or `watch:` line.

Read the `[dotagent] ...` line from session start. It carries `workflow=`, `phase=`, `stop=`, `stalled=`, `next=`, and when the repo differs
from the default also `merge=`, `types=`, `scope=`, `base=`, and `protected=`. Follow them, they come from `/dotagent:setup`.
If the line says `unfinished`, `docs/TODO.md` holds work that is not done yet.

A `[dotagent] first run` line means no config yet:

1. Tell the user in two lines what `auto` does (each PR merges when the review is clean and CI is green, until the finish predicate passes
   or a stop) and that `/dotagent:workflow` changes it.
2. Ask once (see Questions): set up first with `/dotagent:setup` (recommended), or go on with only a TODO. Going on writes no
   `AGENTS.md`, CI, or PR template.
3. Save the answer: `sh "$RUN" set setup minimal` for going on. Then do the task.

A clear task runs to the end. Never guess unstated requirements, paths, or behavior: inspect the code first. For a small one-sentence diff, skip the interview and TODO: verify targets, edit, run the check and proof, and commit. When ambiguous or multi-unit, resolve codebase facts first, then interview one open branch at a time (recommended option + reason) until `goal:`, `finish:`, and `prove:` are concrete. Decide reversible details yourself (`question: choice, because reason` under `## decisions`), and report them. For a wrong requirement, state what is wrong in two lines, build the best version, and ask once at the end. Stop only when the next unit cannot start (`loop.md`).

## Questions

Ask with AskUserQuestion (recommended first); if missing, load with ToolSearch once, else ask numbered in plain text and wait. Headless: pick recommended, say so, continue. Save reusable answers with `sh "$RUN" set`. Report with evidence before confidence: re-run checks after the final edit and cite the exact commit, `path:line`, or command output.

## Delegating

Every spawn (`Explore`, `reviewer`) gets three lines:

- **Objective:** one line, what to find or check, for which PR (the base branch, the `covers`).
- **Output:** the shape you want back. `reviewer`: `clean` or a numbered list of gaps with `path:line` and the fix. `Explore`: `path:line` hits only.
- **Boundaries:** read only, the files in scope, and what is already done (for the reviewer, whether `gate check` says `ok`).

A spawn gets a pointer, not the payload. Prefer Grep and Glob, Read ranges, and independent calls. Agents cannot start agents, so only you
spawn. Invoke each `style=` skill once before you start.

## Start

Run `sh "$RUN" state` first. It prints `run=`, `reason=`, `phase=`, `left=`, `head=`, `progress=`, `stalled=`, and `next=`. Read the top of
`docs/TODO.md`, `git log -1`, and the TODO's `## stopped` block. Never resume from memory.

Check the git hooks: `sh "$RUN" hooks` prints `on`, `off`, or `none`. On `off`, say what is skipped and ask once to enable them; `loop.md`
has the command.

Then look at `docs/TODO.md`, and at `docs/LESSONS.md` when it exists. A PR is unfinished when it has an unticked subtask or an empty `done:` line.

- **Unfinished work and no new task** (`/dotagent:ship` alone, or `continue`): run `sh "$RUN" start continue`, then resume.
- **Unfinished work and a new task:** do not start the new one yet. Ask once: finish the old task first (Recommended, say what is left in one
  line), or drop it and start the new one.
- **No unfinished work and a new task:** `sh "$RUN" start "<the goal in one line>"`, then plan it.
- **Nothing at all:** say there is nothing to continue and ask what to build.

## The loop

The unit is the atom. One unit is one commit, one scoped `Verify:`, one tick, one row in `## log`, one `sh "$RUN" progress <unit>`.

1. Take the next unticked subtask from the first unfinished PR.
2. Change only its files, then run its `Verify:`. A behavior change also runs its `prove:` or the closest real-artifact check.
3. Commit one atomic change, tick the subtask, append one `## log` row with the commit and the evidence pointer.
4. Run `sh "$RUN" progress <unit>`. It prints `moved` or `same`.
5. If `same`, pivot: log the new hypothesis and try a different approach. Four `same` rows in a row means `stop no-progress`.

The loop runs until the `finish:` predicate passes, the PR merges, or a stop fires. It does not wait between units.

## Stop

Read `loop.md` for the table and the procedure. Every stop runs `sh "$RUN" stop <reason> "<one line>"`, writes the `## stopped` block and a
`## log` row, and ends with a `next:` line. Never stop silently, retry the same unit, or turn a stop into a question.

## The team

You lead, in one context: you plan, build every subtask, and fix. The `reviewer` checks each PR in a fresh context, and `Explore`
reads wide. Git, `gh`, and CI are plain commands. Do not hand a subtask to another agent, you already hold what it would need.

## Build

- A one sentence diff: no plan. Edit, run check and proof, commit, open the PR (`merge.md`). Behavior changes require `prove:`, not just the gate (`verify.md`).
- Names say what changed, never plan labels (`milestone-1`, `task-2`, `wip`) or `(#N)`.
- Otherwise read `plan.md`, write the plan, then build each subtask in order: failing test first for new behavior, simplest pass, format, run `Verify:`.
- Commit one line, stage only its files, tick TODO. Out-of-scope files need a path + reason in `files:` first.
- Bug report: reproduce from log/test first, fix root cause, re-run repro (`verify.md`).
- On user correction: append one rule line to `docs/LESSONS.md` (never stage it).
- No unsolicited markdown/summary docs (`docs/TODO.md` only). Comments explain why, not what.
- After subtasks: `sh "$RUN" gate check` (if `stale`, `sh "$RUN" gate run <gate>`). Spawn `reviewer` (Delegating brief), fix gaps, re-run gate if code changed, open PR.

## Resume

Run `sh "$RUN" state` first. `run=stopped` means read `## stopped` and `next:`, then `sh "$RUN" start continue`. `stalled=yes` means the
last two units moved nothing: do not repeat them, pick the smallest next experiment or stop.

Before any new work run `sh "$RUN" gate check`. On `stale` run the repo's whole gate with `sh "$RUN" gate run <the gate command>`. If it
fails, stop with `red-base` and report, a red base is not a place to start a subtask. On `ok` the gate already passed at this commit.

Work out where a PR stopped from git and `gh`, never from memory. In this order, take the first that fits: a merged PR for its branch (write
the url on `done:`), an open PR (go on at CI), commits but no PR (review, then open it), unticked subtasks (do them in order), or nothing
(start the PR from the default branch). Whatever the user typed after `continue` is extra guidance.

## Limits

- Aim for 3 to 8 subtasks and a few hundred changed lines per PR. It is a range, not a limit. A bigger task becomes more PRs.
- Subtasks that touch the same file are never parallel, and you build them one at a time.
- A failed check gets two tries on one hypothesis. A different hypothesis gets its own two tries. A repeated premise stops `premise`.

## Receipt and guardrails

- End every run and every stop with `sh "$RUN" receipt` in the report: the subagents that really ran (`subagents: reviewer 1`).
- Before `gh pr create`, `sh "$RUN" gate check` must say `ok`, and the gate runs once per commit, not once per agent.
- A hook refuses a path in `protected`: do not work around it. A hook refuses an edit outside the PR's `files:`: add the path with a
  reason, then retry. For a long plan, `sh "$SKILL/../../hooks/loop.sh"` runs one fresh process per PR.

For `/goal`: `the finish predicate in docs/TODO.md passes, or the run stopped with a reason and reported it`. End every run, and every
stop, with one line `next:` that names what the user can do now (`continue`, `/dotagent:workflow`, `/dotagent:setup`, or a new task).
