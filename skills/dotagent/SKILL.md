---
name: dotagent
description: "Minimalist orchestrator for tasks, verified loops, review, setup, and workflow. Clarifies ambiguity via interview before coding, proves changes against real artifacts, and prevents premature stops."
argument-hint: "<task> | continue | status | setup | review | workflow"
---
# dotagent

One minimalist skill for every task: small one-sentence fixes run directly without bloat; ambiguous or multi-unit work goes through a crisp interview and a verified loop.

`SKILL` is the folder holding this file. Resolve `RUN` in order: `.dotagent/run.sh` in the workspace, `run_sh=` from the `[dotagent]` start line, or `$SKILL/../../plugin/hooks/run.sh`. On Windows without `sh`/Git Bash, run `python`/`py -3` directly on the matching `guard.py` with the same arguments, and skip `chmod +x`.

The guard automatically writes a human-readable verbose tracker log to `.dotagent/runs.log` (and machine events to `.dotagent/runs.jsonl`, both ignored by git) so you and the user can inspect exactly where the run is at any time.

- Read a reference only when you reach that step (progressive disclosure):
  - `$SKILL/references/plan.md` before planning a multi-unit task (TODO layout, SOLID/Clean Code/YAGNI/KISS, vertical slice, UX feel).
  - `$SKILL/references/loop.md` before the first unit or on any stop (`state`, pivot/stall rules, context budget, stop table).
  - `$SKILL/references/verify.md` before a behavior change (proof ladder, feature map, liveness, deadlock freedom, linearizability, non-vacuous checks, explicit state).
  - `$SKILL/references/merge.md` before pushing, opening a PR, or merging.
  - `$SKILL/references/fanout.md` before parallel read-only verification, arena, interrogate, or panel.
  - `$SKILL/references/production.md` before a PR with `release:`, `watch:`, or `rollback:`.

## Dispatch

- **No argument, or `status`:** run `sh "$RUN" state` (if no `.dotagent/` yet and no `[dotagent]` line, report that setup has not run) and end with `next:` (`/dotagent <task>`, `continue`, `/dotagent setup`, or `/dotagent workflow`).
- **`continue` (any wording):** resume from `sh "$RUN" state`, `docs/TODO.md`, `git log -1`, and `## stopped` — never from memory.
- **`stop` or `pause`:** write `## stopped` with `reason: needs-human`, run `sh "$RUN" stop needs-human "paused by user"`, and end with `next:`.
- **`workflow [local|auto]`:** with an argument run `sh "$RUN" set workflow <arg>`; with none run `sh "$RUN" show`.
- **`setup`:** read `$SKILL/../../plugin/SETUP.md` (or `docs/SETUP-AGENT.md`) and follow it for the current harness (`antigravity` when running in Antigravity).
- **`review [<pr>]`:** read `$SKILL/../../plugin/skills/review/SKILL.md` and run it using the resolved `RUN` and `$SKILL/references/fanout.md`.
- **`<task>`:** run the loop below.

## 1. Understand & Interview (zero hallucination)

- Inspect the relevant files first (`rg`/grep + ranged reads). Never guess unstated paths, symbols, config, or behavior.
- **Small, clear one-sentence diff:** skip the interview and `docs/TODO.md`. Make the minimal surgical change, run the scoped check and real-artifact proof, commit (one line, `type(scope): summary`, no trailer), and report with real evidence.
- **Ambiguous or multi-unit task:** do **not** write implementation code yet. Resolve facts the codebase already answers, then interview the user (recommended option first with a 1-line reason, walking one open decision branch at a time) until scope, boundaries, edge cases, and a checkable `finish:` predicate + `prove:` are unambiguous.
- Decide reversible engineering details yourself and log `question: choice, because reason` under `## decisions` in `docs/TODO.md`. Stop with `needs-human` or `question` only when the next unit cannot start without the user.

## 2. Verified Loop

Read the `[dotagent] ...` capsule (`workflow=`, `phase=`, `stop=`, `stalled=`, `next=`, `run_sh=`). Run `sh "$RUN" state` and `sh "$RUN" hooks` first. On `[dotagent] first run`, explain `auto` vs `local` in two lines and ask once: run `/dotagent setup` (recommended) or `sh "$RUN" set setup minimal`.

1. **Start & Plan:** `sh "$RUN" start "<goal>"` (or confirm whether to finish/drop existing unfinished work first), read `references/plan.md`, write `docs/TODO.md` read-only (`sh "$RUN" phase plan` then `phase build`), and keep each subtask atomic (1–3 files, one `Verify:`).
2. **Build one unit:** change only its `files:`, write a failing test first for new behavior, make the minimal pass, format, run `Verify:` and `prove:`. Never weaken, skip, or delete tests to get green.
3. **Commit & Progress:** commit one line (`type(scope): summary`, no plan labels, no `(#N)`, no trailer), tick the subtask, append a `## log` row with commit/pointer, and run `sh "$RUN" progress <unit>`. Two `same` rows trigger a pivot with a new hypothesis in `## log`; four `same` rows stop `no-progress`.
4. **Gate & Fresh Review:** run `sh "$RUN" gate check` (on `stale`, run `sh "$RUN" gate run <gate>`). Spawn the `reviewer` subagent in a fresh context with a 3-line brief (`Objective`, `Output`, `Boundaries`). Fix any gaps, re-run the gate if code changed, then ship per `references/merge.md`.
5. **Long-running work:** run long builds/watches in the background without polling in a sleep loop; wait for completion notifications. Never emit a `Stop` without finishing `finish:` or recording `sh "$RUN" stop <reason> "<one line>"` + `## stopped`.

## 3. Evidence Before Confidence

Never claim a fix, pass, or completion from memory or stale output. Re-run the check after the final edit, cite exact `file:line`, commit SHA, or command output, include `sh "$RUN" receipt` when subagents ran, and end with one `next:` line.
