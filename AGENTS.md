# dotagent

A Claude Code plugin: skills, agents, a guard hook, and templates for a small agent workflow. Generic working rules come from the dotagent, the facts below are this repo's.

## Commands

- Build: none, the plugin is plain files.
- Run: none.
- Format: none. Lint: none.
- Syntax: `python3 -m py_compile plugin/hooks/guard.py && sh -n plugin/hooks/run.sh && sh -n plugin/hooks/loop.sh && bash -n .githooks/pre-commit .githooks/commit-msg .githooks/pre-push`
- Test: `bash tests/hooks.test.sh && node --test tests/ship.test.mjs && node --test tests/skills.test.mjs && node --test tests/marketplace.test.mjs && python3 scripts/workflow-svg.py --check`
- One file: `node --test tests/ship.test.mjs`, or `bash tests/hooks.test.sh` for the guard only.

## Architecture

- Style: a plugin package of files, no service. Structure: by role, one folder per kind of file.
- Coupling: `plugin/` never reads `tests/` or `scripts/`. Dependencies point from the tests to the plugin, never back. Enforced by grep for now, no boundary check yet.

## Modules

- `plugin/hooks/`: the guard (`guard.py`) and its shell entry (`run.sh`). Public interface: `run.sh`. May depend on: nothing in the repo.
- `plugin/skills/`: the commands `setup`, `ship`, `workflow`, `review`, `dotagent`. Public interface: each `SKILL.md`. May depend on: `hooks/run.sh`, `agents/`, `templates/`.
- `plugin/agents/`: `reviewer`, the one subagent. May depend on: nothing in the repo.
- `plugin/templates/`: files copied into a user's repo, mirroring its paths, including `.codex/` and `.commandcode/`. May depend on: nothing.
- `.antigravity-plugin/`, `hooks.json`, `agents/reviewer.md`, `skills/dotagent/`: native Antigravity plugin (manifest, hooks, subagent, unified minimalist skill). May depend on: `plugin/hooks/run.sh`, `plugin/skills/`.
- `skills/dotagent-ship/`: the portable skill, byte identical to the template copy. May depend on: nothing.
- `hooks/`: the Codex hook entry at the repo root. May depend on: `plugin/hooks/run.sh`.
- `tests/`: the guard tests and the skill tests. May depend on: `plugin/`.
- `scripts/`: the release notes script and the diagram svg script. May read `plugin/`, never written back by it.

## Rules

- Every change goes through a PR into `main`. No direct push. The release gate is `docs/RELEASE-CHECKLIST.md`.
- Merging a change to `plugin/.claude-plugin/plugin.json` or `CHANGELOG.md` tags a release (`.github/workflows/release.yml`). Keep `.antigravity-plugin/plugin.json` and `.codex-plugin/plugin.json` versions in sync. Bump the version only with the user's yes.
- Commits are one line, `type(scope): summary`, no trailer. Scopes: plugin, skills, ship, workflow, review, hooks, guard, setup, templates, readme, changelog, repo, ci.
- Names say what changed. Never a plan label such as `milestone-1`, `task-2`, or `wip`, and never `(#N)`.
- Planning notes stay local: keep them untracked and listed in `.git/info/exclude`, never in `.gitignore`, and never pushed.
- Never edit protected paths (`protected` in `.dotagent/config.json`: `release.yml`, `LICENSE`, `plugin/.claude-plugin/plugin.json`). The guard refuses it.
