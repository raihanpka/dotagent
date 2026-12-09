#!/usr/bin/env bash
# Runs every guard case against hooks/run.sh (which runs guard.py) and fails on the first wrong exit code.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
guard="$here/plugin/hooks/run.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
pass=0
fail=0

# cfg <json> writes the project config, expect <name> <want exit> <json> [VAR=value ...]
mkdir -p "$tmp/proj/.dotagent"
export CLAUDE_PROJECT_DIR="$tmp/proj"
cfg() { printf '%s' "$1" > "$tmp/proj/.dotagent/config.json"; }
expect() {
  local name="$1" want="$2" json="$3"
  shift 3
  local got
  printf '%s' "$json" | env "$@" sh "$guard" >/dev/null 2>&1
  got=$?
  if [ "$got" -eq "$want" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL $name: want $want got $got"
  fi
}

bash_json() { jq -nc --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c}}'; }

# commit style
cfg '{"em_dash":"block","emoji":"block"}'
expect "commit ok" 0 "$(bash_json 'git commit -m "feat(auth): add login"')"
expect "commit scope ok" 0 "$(bash_json 'git commit -m "fix(list): stop crash on empty list"')"
expect "commit needs a scope" 2 "$(bash_json 'git commit -m "fix: stop crash on empty list"')"
expect "commit hotfix type ok" 0 "$(bash_json 'git commit -m "hotfix(api): restore the health route"')"
expect "commit bad type" 2 "$(bash_json 'git commit -m "added login"')"
expect "commit two -m" 2 "$(bash_json 'git commit -m "feat: a" -m "body"')"
expect "commit heredoc" 2 "$(bash_json $'git commit -m "$(cat <<\'EOF\'\nfeat: a\n\nbody\nEOF\n)"')"
expect "commit trailer" 2 "$(bash_json 'git commit -m "feat: a Co-Authored-By: X"')"
expect "commit em dash" 2 "$(bash_json 'git commit -m "feat: add — login"')"
expect "commit amend no msg" 0 "$(bash_json 'git commit --amend --no-edit')"
expect "chained add and commit" 0 "$(bash_json $'git add a.txt\ngit commit -m "chore(repo): tidy"')"
expect "not a commit" 0 "$(bash_json 'git status')"

# plan labels never name a commit or a PR
expect "commit milestone label" 2 "$(bash_json 'git commit -m "feat(milestone-1): add login"')"
expect "commit finishing task" 2 "$(bash_json 'git commit -m "feat(auth): finishing task-1"')"
expect "commit task number" 2 "$(bash_json 'git commit -m "fix(api): task 2 done"')"
expect "commit slice label" 2 "$(bash_json 'git commit -m "chore(repo): slice-3"')"
expect "commit wip" 2 "$(bash_json 'git commit -m "feat(a): wip login"')"
expect "commit todo scope" 2 "$(bash_json 'git commit -m "feat(todo): add login"')"
expect "commit real task word ok" 0 "$(bash_json 'git commit -m "feat(tasks): add the task list endpoint"')"
expect "commit milestone feature ok" 0 "$(bash_json 'git commit -m "feat(billing): add milestone payments"')"
expect "pr title label" 2 "$(bash_json 'gh pr create --title "feat(milestone-2): add overview" --body "text"')"
expect "merge subject label is not checked" 0 "$(bash_json 'gh pr merge 5 --squash --subject "feat: finish task 3 (#5)" --body "- 1a2b3c4 fix(a): x"')"

# the git hooks format and lint, so they are never skipped
expect "commit no-verify" 2 "$(bash_json 'git commit --no-verify -m "feat(a): add x"')"
expect "commit -n" 2 "$(bash_json 'git commit -n -m "feat(a): add x"')"
expect "commit -nm" 2 "$(bash_json 'git commit -nm "feat(a): add x"')"
expect "push no-verify" 2 "$(bash_json 'git push --no-verify origin feat/x')"
expect "commit -am ok" 0 "$(bash_json 'git commit -am "feat(a): add x"')"
expect "commit with n in the message ok" 0 "$(bash_json 'git commit -m "fix(net): handle -n flag"')"
expect "commit real stage word ok" 0 "$(bash_json 'git commit -m "feat(parser): support stage 2 syntax"')"
expect "commit real part word ok" 0 "$(bash_json 'git commit -m "feat(parser): read part 3 of the header"')"

# the PR number is added by GitHub, never written in a commit or a PR title
expect "commit with PR number" 2 "$(bash_json 'git commit -m "feat(a): add login (#12)"')"
expect "revert commit may carry it" 0 "$(bash_json 'git commit -m "revert(a): Revert add login (#12)"')"
expect "pr title with number" 2 "$(bash_json 'gh pr create --title "feat(a): add login (#12)" --body "text"')"
expect "pr body may reference issues" 0 "$(bash_json 'gh pr create --title "fix: a" --body "Fixes #12"')"

# pull request
expect "pr ok" 0 "$(bash_json 'gh pr create --title "fix: stop crash" --body "text"')"
expect "pr scoped title ok" 0 "$(bash_json 'gh pr create --title "feat(home): add overview" --body "text"')"
expect "pr bad title" 2 "$(bash_json 'gh pr create --title "Stop crash" --body "text"')"
expect "pr em dash body" 2 "$(bash_json 'gh pr create --title "fix: a" --body "a — b"')"

expect "commit emoji" 2 "$(bash_json 'git commit -m "feat(a): add thing 🚀"')"
cfg '{}'
expect "commit emoji blocked by default" 2 "$(bash_json 'git commit -m "feat(a): add thing 🚀"')"
cfg '{"emoji":"allow"}'
expect "commit emoji allowed when the user asks" 0 "$(bash_json 'git commit -m "feat(a): add thing 🚀"')"
cfg '{"em_dash":"block","emoji":"block"}'
expect "pr body emoji" 2 "$(bash_json 'gh pr create --title "fix: a" --body "text 🤖 Generated with Claude Code"')"

# merge level
cfg '{"workflow":"adapt"}'
expect "adapt blocks a merge" 2 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
cfg '{"workflow":"autopilott"}'
expect "workflow typo blocks" 2 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
cfg 'not json'
expect "merge bad file blocks" 2 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
cfg '{"scale":"large"}'
expect "workflow key missing is autopilot" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
rm "$tmp/proj/.dotagent/config.json"
expect "workflow default is autopilot" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
expect "merge admin is refused" 2 "$(bash_json 'gh pr merge 5 --squash --admin --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
cfg '{"workflow":"autopilot"}'
expect "autopilot merge ok" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
cfg '{"workflow":"autopilot"}'
expect "autopilot merge ok again" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
expect "merge wrong number is not checked" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#6)" --body "- 1a2b3c4 fix(a): x"')"
expect "merge commit is refused when the repo merges by squash" 2 "$(bash_json 'gh pr merge 5 --merge --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"')"
expect "rebase is refused when the repo merges by squash" 2 "$(bash_json 'gh pr merge 5 --rebase')"
expect "squash needs no subject" 0 "$(bash_json 'gh pr merge 5 --squash --body "- 1a2b3c4 fix(a): x"')"
expect "squash needs no body" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)"')"
expect "squash empty body passes" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body ""')"
expect "squash prose body passes" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "long text"')"
expect "squash body with a co-author is refused" 2 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x
Co-Authored-By: X <x@y.z>"')"
expect "squash body with many commits ok" 0 "$(bash_json 'gh pr merge 5 --squash --delete-branch --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x
- 5d6e7f8 test(a): y"')"
expect "squash body file passes" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a (#5)" --body-file b.md')"
expect "merge subject needs no number" 0 "$(bash_json 'gh pr merge 5 --squash --subject "fix: a" --body "- 1a2b3c4 fix(a): x"')"
cfg '{}'

# em dash in written files
cfg '{"em_dash":"block"}'
expect "write em dash" 2 '{"tool_name":"Write","tool_input":{"file_path":"a.md","content":"a — b"}}'
expect "edit em dash" 2 '{"tool_name":"Edit","tool_input":{"file_path":"a.md","new_string":"a — b"}}'
expect "write clean" 0 '{"tool_name":"Write","tool_input":{"file_path":"a.md","content":"a, b"}}'
cfg '{}'
expect "write em dash blocked by default" 2 '{"tool_name":"Write","tool_input":{"file_path":"a.md","content":"a — b"}}'
cfg '{"em_dash":"allow"}'
expect "write em dash allowed when the user asks" 0 '{"tool_name":"Write","tool_input":{"file_path":"a.md","content":"a — b"}}'
cfg '{"em_dash":"nope"}'
expect "a wrong em dash value stays blocked" 2 '{"tool_name":"Write","tool_input":{"file_path":"a.md","content":"a — b"}}'
expect "commit generated-by" 2 "$(bash_json 'git commit -m "feat(a): add login Generated with Claude Code"')"
expect "commit signed-off-by" 2 "$(bash_json 'git commit -m "feat(a): add login Signed-off-by: X"')"
expect "pr body generated-by" 2 "$(bash_json 'gh pr create --title "fix: a" --body "text. Generated with [Claude Code](https://claude.com/claude-code)"')"
expect "pr body co-authored" 2 "$(bash_json 'gh pr create --title "fix: a" --body "text Co-Authored-By: X"')"
expect "commit mentions claude code ok" 0 "$(bash_json 'git commit -m "docs(readme): explain the Claude Code install"')"
expect "pr body clean ok" 0 "$(bash_json 'gh pr create --title "fix: a" --body "Adds the thing. Tests pass."')"
expect "commit em dash blocked by default" 2 "$(bash_json 'git commit -m "feat(a): add — login"')"
cfg '{"em_dash":"allow"}'
expect "commit em dash allowed when the user asks" 0 "$(bash_json 'git commit -m "feat(a): add — login"')"
cfg '{"em_dash":"block","emoji":"block"}'
expect "config edit blocked" 2 "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$tmp/proj/.dotagent/config.json\",\"content\":\"{}\"}}"
expect "a config copy in a subfolder is not the config" 0 "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$tmp/proj/sub/x/.dotagent/config.json\",\"content\":\"{}\"}}"

# set validates and writes the config
set_out="$(sh "$guard" set workflow adapt)"
[ "$set_out" = "workflow=local" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL set merge: $set_out"; }
sh "$guard" set workflow sometimes >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL set accepts a bad value"; } || pass=$((pass + 1))
sh "$guard" set color red >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL set accepts a bad key"; } || pass=$((pass + 1))
cfg '{}'

# planning is read-only except docs/TODO.md
sh "$guard" phase plan >/dev/null
expect "plan blocks code write" 2 '{"tool_name":"Write","tool_input":{"file_path":"src/a.go","content":"x"}}'
expect "plan blocks code edit" 2 '{"tool_name":"Edit","tool_input":{"file_path":"src/a.go","new_string":"x"}}'
expect "plan allows the TODO" 0 '{"tool_name":"Write","tool_input":{"file_path":"/r/docs/TODO.md","content":"x"}}'
expect "plan blocks other TODO.md" 2 '{"tool_name":"Write","tool_input":{"file_path":"/r/other-docs/TODO.md","content":"x"}}'
expect "plan blocks commit" 2 "$(bash_json 'git commit -m "feat(a): add thing"')"
expect "plan blocks push" 2 "$(bash_json 'git push -u origin feat/x')"
expect "plan blocks a redirect" 2 "$(bash_json 'echo x > src/a.go')"
expect "plan blocks sed -i" 2 "$(bash_json 'sed -i s/a/b/ src/a.go')"
expect "plan blocks git checkout --" 2 "$(bash_json 'git checkout -- src/a.go')"
expect "plan allows the TODO via shell" 0 "$(bash_json 'cat > docs/TODO.md')"
expect "plan allows stderr redirect" 0 "$(bash_json 'grep -rn foo src 2>/dev/null')"
expect "plan allows the branch cut" 0 "$(bash_json 'git checkout -b feat/x')"
expect "plan allows reading" 0 "$(bash_json 'git diff main...HEAD')"
sh "$guard" phase build >/dev/null
expect "build allows code write" 0 '{"tool_name":"Write","tool_input":{"file_path":"src/a.go","content":"x"}}'
sh "$guard" phase plan >/dev/null
printf '{"hook_event_name":"SessionStart"}' | sh "$guard" >/dev/null
expect "session start clears the plan marker" 0 '{"tool_name":"Write","tool_input":{"file_path":"src/a.go","content":"x"}}'
sh "$guard" phase plan >/dev/null
printf '{"t": 1, "phase": "plan"}\n' > "$tmp/proj/.dotagent/runs.jsonl"
expect "a stale plan marker is ignored" 0 '{"tool_name":"Write","tool_input":{"file_path":"src/a.go","content":"x"}}'
sh "$guard" phase done >/dev/null

# the config file is changed only through run.sh
expect "config redirect blocked" 2 "$(bash_json 'echo {} > .dotagent/config.json')"
expect "config sed blocked" 2 "$(bash_json 'sed -i s/off/full/ .dotagent/config.json')"
expect "config read ok" 0 "$(bash_json 'cat .dotagent/config.json')"
expect "config set via run.sh ok" 0 "$(bash_json 'sh /p/hooks/run.sh set workflow off')"

# large file reads
seq 1 501 > "$tmp/big.txt"
seq 1 500 > "$tmp/ok.txt"
seq 1 900 > "$tmp/big.g.dart"
expect "read big is never blocked" 0 "{\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"$tmp/big.txt\"}}"
expect "read 500 ok" 0 "{\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"$tmp/ok.txt\"}}"
expect "read big with range ok" 0 "{\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"$tmp/big.txt\",\"offset\":10,\"limit\":50}}"
expect "read generated ok" 0 "{\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"$tmp/big.g.dart\"}}"
expect "read missing ok" 0 "{\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"$tmp/none.txt\"}}"

# session start prints the active settings
cfg '{"scale":"large","merge":"full","style_skills":"caveman"}'
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"scale"*) fail=$((fail + 1)); echo "FAIL session line still names the scale: $out" ;; *"workflow=auto"*"style=caveman"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL session start: $out" ;; esac

# git hooks: shipped and on, shipped and off, or not shipped
g="$tmp/gitproj"
mkdir -p "$g/.githooks" && git -C "$g" init -q
[ "$(CLAUDE_PROJECT_DIR=$g sh "$guard" hooks)" = "off" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL hooks off"; }
out="$(printf '{"hook_event_name":"SessionStart"}' | CLAUDE_PROJECT_DIR=$g sh "$guard")"
case "$out" in *"git hooks are off"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL hooks off line: $out" ;; esac
git -C "$g" config core.hooksPath .githooks
[ "$(CLAUDE_PROJECT_DIR=$g sh "$guard" hooks)" = "on" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL hooks on"; }
out="$(printf '{"hook_event_name":"SessionStart"}' | CLAUDE_PROJECT_DIR=$g sh "$guard")"
case "$out" in *"git hooks are off"*) fail=$((fail + 1)); echo "FAIL hooks on but warned" ;; *) pass=$((pass + 1)) ;; esac
[ "$(CLAUDE_PROJECT_DIR=$tmp/proj sh "$guard" hooks)" = "none" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL hooks none"; }

# unfinished work is announced at session start so a bare "continue" can resume it
cfg '{}'
mkdir -p "$tmp/proj/docs"
printf '# TODO: x\n\n## PR 1: feat(a): add a\n\n- [x] 1.1 (S) `feat(a): add a`. x.\n\ndone: https://x/pr/1\n\n## PR 2: feat(b): add b\n\n- [ ] 2.1 (S) `feat(b): add b`. x.\n\ndone:\n' > "$tmp/proj/docs/TODO.md"
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"unfinished: 1 PR(s)"*"feat(b): add b"*"continue"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL unfinished line: $out" ;; esac
printf '# TODO: x\n\n## PR 1: feat(a): add a\n\n- [x] 1.1 (S) `feat(a): add a`. x.\n\ndone: https://x/pr/1\n' > "$tmp/proj/docs/TODO.md"
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *unfinished*) fail=$((fail + 1)); echo "FAIL a finished plan is announced: $out" ;; *) pass=$((pass + 1)) ;; esac
printf '# TODO: x\n\n## PR 1: feat(a): add a\n\n- [x] 1.1 (S) `feat(a): add a`. x.\n\ndone:\n' > "$tmp/proj/docs/TODO.md"
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"unfinished: 1 PR(s)"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL an unmerged PR is not unfinished: $out" ;; esac

# protected paths, per-PR file scope, subagent receipt
cfg '{"protected":"db/migrations/**,.github/CODEOWNERS"}'
expect "protected path blocks" 2 '{"tool_name":"Edit","tool_input":{"file_path":"db/migrations/001_a.sql","new_string":"x"}}'
expect "protected exact file blocks" 2 '{"tool_name":"Write","tool_input":{"file_path":".github/CODEOWNERS","content":"x"}}'
expect "unprotected path ok" 0 '{"tool_name":"Write","tool_input":{"file_path":"src/a.go","content":"x"}}'
expect "shell redirect to a protected path" 2 "$(bash_json 'echo x > db/migrations/001.sql')"
expect "sed -i a protected path" 2 "$(bash_json 'sed -i s/a/b/ db/migrations/001.sql')"
expect "rm a protected path" 2 "$(bash_json 'rm db/migrations/001.sql')"
expect "git rm a protected path" 2 "$(bash_json 'git rm db/migrations/001.sql')"
expect "git checkout a protected path" 2 "$(bash_json 'git checkout -- db/migrations/001.sql')"
expect "cp to a protected path" 2 "$(bash_json 'cp /tmp/x db/migrations/002.sql')"
expect "read a protected path" 0 "$(bash_json 'grep -rn foo db/migrations')"
expect "read redirect to /dev/null" 0 "$(bash_json 'grep -rn foo db/migrations > /dev/null')"
expect "write outside protected" 0 "$(bash_json 'echo x > src/a.js')"
cfg '{}'
printf '# TODO: x\n\n## PR 1: feat(a): add a\nfiles: internal/a/**, internal/app/app.go\n\n- [ ] 1.1 (S) `feat(a): add a`. x.\n\ndone:\n' > "$tmp/proj/docs/TODO.md"
sh "$guard" phase build >/dev/null
expect "scope allows a listed folder" 0 '{"tool_name":"Edit","tool_input":{"file_path":"internal/a/x/y.go","new_string":"x"}}'
expect "scope allows a listed file" 0 '{"tool_name":"Edit","tool_input":{"file_path":"internal/app/app.go","new_string":"x"}}'
expect "scope blocks an unlisted file" 2 '{"tool_name":"Edit","tool_input":{"file_path":"internal/b/z.go","new_string":"x"}}'
expect "scope allows the TODO" 0 '{"tool_name":"Edit","tool_input":{"file_path":"docs/TODO.md","new_string":"x"}}'
sh "$guard" phase done >/dev/null
expect "scope is off outside a build" 0 '{"tool_name":"Edit","tool_input":{"file_path":"internal/b/z.go","new_string":"x"}}'
printf '# TODO: x\n\n## PR 1: feat(a): add a\n\n- [ ] 1.1 (S) `feat(a): add a`. x.\n\ndone:\n' > "$tmp/proj/docs/TODO.md"
sh "$guard" phase build >/dev/null
expect "no files line means no scope" 0 '{"tool_name":"Edit","tool_input":{"file_path":"internal/b/z.go","new_string":"x"}}'
sh "$guard" phase done >/dev/null
printf '{"hook_event_name":"SessionStart"}' | sh "$guard" >/dev/null
expect "agent spawn is never blocked" 0 '{"tool_name":"Agent","tool_input":{"subagent_type":"dotagent:explore"}}'
expect "second spawn" 0 '{"tool_name":"Agent","tool_input":{"subagent_type":"dotagent:explore"}}'
expect "reviewer spawn" 0 '{"tool_name":"Agent","tool_input":{"subagent_type":"dotagent:reviewer"}}'
out="$(sh "$guard" receipt)"
case "$out" in "subagents: explore 2, reviewer 1") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL receipt: $out" ;; esac
out="$(sh "$guard" status)"
case "$out" in 1) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL status: $out" ;; esac
printf '{"hook_event_name":"SessionStart"}' | sh "$guard" >/dev/null
out="$(sh "$guard" receipt)"
case "$out" in "subagents: none") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL receipt reset: $out" ;; esac

# first run line and protected in the session line
rm -f "$tmp/proj/.dotagent/config.json"
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"scale"*) fail=$((fail + 1)); echo "FAIL first run line names the scale: $out" ;; *"first run"*"workflow=auto"*"tracked files"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL first run line: $out" ;; esac
cfg '{"scale":"medium","protected":"go.sum"}'
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"first run"*) fail=$((fail + 1)); echo "FAIL first run shown with a config: $out" ;; *"protected=go.sum"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL protected in line: $out" ;; esac
cfg '{}'

# saved answers, the git exclude entry, and the first run line
sh "$guard" set setup minimal >/dev/null && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL set setup"; }
sh "$guard" set setup maybe >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL setup accepts a bad value"; } || pass=$((pass + 1))
sh "$guard" set hooks declined >/dev/null && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL set hooks"; }
case "$(sh "$guard" show)" in *"setup=minimal"*"hooks=declined"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL show answers: $(sh "$guard" show)";; esac
cfg '{}'
x="$tmp/exproj"
mkdir -p "$x" && git -C "$x" init -q
CLAUDE_PROJECT_DIR=$x sh "$guard" set workflow checkpoint >/dev/null
CLAUDE_PROJECT_DIR=$x sh "$guard" set workflow autopilot >/dev/null
[ "$(git -C "$x" status --porcelain)" = "" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL config is not ignored: $(git -C "$x" status --porcelain)"; }
[ "$(grep -c '^.dotagent/$' "$x/.git/info/exclude")" = "1" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL exclude line is not written once"; }
out="$(printf '{"hook_event_name":"SessionStart"}' | CLAUDE_PROJECT_DIR=$x sh "$guard")"
case "$out" in *"first run"*) fail=$((fail + 1)); echo "FAIL first run after saving the workflow: $out" ;; *) pass=$((pass + 1)) ;; esac

# the scale setting is gone: set refuses it with a hint, and an old config that still has it loads as before
out="$(sh "$guard" set scale medium 2>&1)" && { fail=$((fail + 1)); echo "FAIL set scale is accepted"; } || case "$out" in *"scale was removed"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL set scale hint: $out" ;; esac
cfg '{"scale":"large"}'
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"first run"*|*"scale"*) fail=$((fail + 1)); echo "FAIL an old scale key: $out" ;; *"workflow=auto"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL old scale session line: $out" ;; esac
cfg '{}'

# workflow modes: auto and local. The old names autopilot, checkpoint, adapt, and ask map to one of the two.
SQ='--squash --subject "fix: a (#5)" --body "- 1a2b3c4 fix(a): x"'
cfg '{"workflow":"autopilot"}'
expect "autopilot pushes" 0 "$(bash_json 'git push origin feat/a')"
expect "autopilot opens a PR" 0 "$(bash_json 'gh pr create --title "fix: a" --body "text"')"
cfg '{"workflow":"adapt"}'
expect "adapt never pushes" 2 "$(bash_json 'git push origin feat/a')"
expect "adapt never opens a PR" 2 "$(bash_json 'gh pr create --title "fix: a" --body "text"')"
expect "adapt never merges on the remote" 2 "$(bash_json "gh pr merge 5 $SQ")"
expect "adapt keeps local commits" 0 "$(bash_json 'git commit -m "feat(a): add a"')"
expect "adapt allows a local squash" 0 "$(bash_json 'git merge --squash feat/a')"
cfg '{"workflow":"checkpoint"}'
expect "checkpoint maps to local and never pushes" 2 "$(bash_json 'git push origin feat/a')"
expect "checkpoint keeps local commits" 0 "$(bash_json 'git commit -m "feat(a): add a"')"
cfg '{"workflow":"ask"}'
expect "ask maps to local and never pushes" 2 "$(bash_json 'git push origin feat/a')"
cfg '{"workflow":"local"}'
expect "local never pushes" 2 "$(bash_json 'git push origin feat/a')"
expect "local never merges on the remote" 2 "$(bash_json "gh pr merge 5 $SQ")"
expect "local keeps local commits" 0 "$(bash_json 'git commit -m "feat(a): add a"')"
cfg '{"workflow":"auto"}'
expect "auto pushes" 0 "$(bash_json 'git push origin feat/a')"
expect "auto merges" 0 "$(bash_json "gh pr merge 5 $SQ")"
for pair in "autopilot auto" "checkpoint local" "adapt local" "auto auto" "local local"; do
  set -- $pair
  [ "$(sh "$guard" set workflow "$1")" = "workflow=$2" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL set workflow $1 is not saved as $2"; }
done
sh "$guard" set workflow ask >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL set workflow accepts ask"; } || pass=$((pass + 1))
cfg '{"workflow":"adapt"}'
case "$(sh "$guard" show)" in *"workflow=local"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL old adapt in the file: $(sh "$guard" show)" ;; esac
cfg '{"workflow":"checkpoint"}'
case "$(sh "$guard" show)" in *"workflow=local"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL old checkpoint in the file: $(sh "$guard" show)" ;; esac
cfg '{"workflow":"autopilot"}'
case "$(sh "$guard" show)" in *"workflow=auto"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL old autopilot in the file: $(sh "$guard" show)" ;; esac
# the old merge key is read once
cfg '{"merge":"on-green"}'
case "$(sh "$guard" show)" in *"workflow=auto"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL old on-green: $(sh "$guard" show)" ;; esac
cfg '{"merge":"full"}'
case "$(sh "$guard" show)" in *"workflow=auto"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL old full: $(sh "$guard" show)" ;; esac
cfg '{"merge":"off"}'
case "$(sh "$guard" show)" in *"workflow=local"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL old off: $(sh "$guard" show)" ;; esac
cfg '{"merge":"sometimes"}'
case "$(sh "$guard" show)" in *"workflow=local"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL old typo: $(sh "$guard" show)" ;; esac
cfg 'not json'
case "$(sh "$guard" show)" in *"workflow=local"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL broken file: $(sh "$guard" show)" ;; esac
cfg '{}'

# force push, and the hash list in a local squash commit
cfg '{"workflow":"autopilot"}'
expect "force push is refused" 2 "$(bash_json 'git push --force origin feat/a')"
expect "short force push is refused" 2 "$(bash_json 'git push -f origin feat/a')"
expect "force with lease is allowed" 0 "$(bash_json 'git push --force-with-lease origin feat/a')"
expect "squash commit with a hash list" 0 "$(bash_json 'git commit -m "feat(tasks): paginate the task list

- 1a2b3c4 test(tasks): cover the pages
- 5d6e7f8 feat(tasks): page the list"')"
expect "commit body with prose is refused" 2 "$(bash_json 'git commit -m "feat(tasks): paginate

this adds paging"')"
expect "commit body with a trailer is refused" 2 "$(bash_json 'git commit -m "feat(tasks): paginate

- 1a2b3c4 feat(tasks): x
Co-Authored-By: X <x@y.z>"')"
cfg '{}'

# the session line carries the saved answers
cfg '{"scale":"medium","setup":"minimal","hooks":"declined"}'
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"setup=minimal hooks=declined"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL answers in the session line: $out" ;; esac
cfg '{}'

# deleting a test asks the user, other deletes pass
cfg '{}'
expect "rm of a js test passes" 0 "$(bash_json 'rm tests/a.test.js')"
expect "git rm of a go test passes" 0 "$(bash_json 'git rm internal/x/x_test.go')"
expect "rm of a python test passes" 0 "$(bash_json 'rm -f pkg/test_login.py')"
expect "rm of the tests folder passes" 0 "$(bash_json 'rm -rf tests')"
expect "git rm after another command passes" 0 "$(bash_json 'git add a && git rm -q src/__tests__/a.js')"
expect "rm of a source file" 0 "$(bash_json 'rm src/a.js')"
expect "git rm of a source file" 0 "$(bash_json 'git rm src/login.go')"
expect "rm of a log" 0 "$(bash_json 'rm -f build/out.log')"
expect "a file named like test data is fine" 0 "$(bash_json 'rm test_data.txt')"
expect "grep for a test is fine" 0 "$(bash_json 'grep -rn rm tests/a.test.js')"

# a repo flow that is not the default: commit types, an optional scope, the merge method, and the base branch
cfg '{}'
expect "default needs a scope" 2 "$(bash_json 'git commit -m "feat: add a"')"
cfg '{"commit_types":"feat,fix,chore"}'
expect "a listed type is fine" 0 "$(bash_json 'git commit -m "chore(a): add a"')"
expect "an unlisted type is refused" 2 "$(bash_json 'git commit -m "docs(a): add a"')"
expect "a PR title follows the listed types" 2 "$(bash_json 'gh pr create --title "docs(a): add a" --body "text"')"
cfg '{"commit_scope":"optional"}'
expect "an optional scope may be left out" 0 "$(bash_json 'git commit -m "feat: add a"')"
expect "an optional scope may be given" 0 "$(bash_json 'git commit -m "feat(a): add a"')"
expect "an optional scope still needs a type" 2 "$(bash_json 'git commit -m "added a"')"
cfg '{"merge_method":"merge"}'
expect "merge method merge accepts --merge" 0 "$(bash_json 'gh pr merge 5 --merge --delete-branch')"
expect "merge method merge refuses --squash" 2 "$(bash_json "gh pr merge 5 $SQ")"
expect "merge method merge refuses --rebase" 2 "$(bash_json 'gh pr merge 5 --rebase')"
expect "merge method merge refuses --admin" 2 "$(bash_json 'gh pr merge 5 --merge --admin')"
expect "merge method merge refuses a trailer" 2 "$(bash_json 'gh pr merge 5 --merge --body "Co-Authored-By: a <a@b>"')"
cfg '{"merge_method":"rebase"}'
expect "merge method rebase accepts --rebase" 0 "$(bash_json 'gh pr merge 5 --rebase --delete-branch')"
expect "merge method rebase refuses --merge" 2 "$(bash_json 'gh pr merge 5 --merge')"
expect "merge method rebase refuses a bare merge" 2 "$(bash_json 'gh pr merge 5')"
cfg '{"workflow":"auto"}'
expect "the default merge is still a squash" 2 "$(bash_json 'gh pr merge 5 --merge')"
for pair in "merge_method rebase" "merge_method merge" "commit_scope optional" "commit_types feat,fix" "base_branch develop" "base_branch release/1.x"; do
  set -- $pair
  [ "$(sh "$guard" set "$1" "$2")" = "$1=$2" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL set $1 $2"; }
done
for pair in "merge_method octopus" "commit_scope never" "commit_types Feat,Fix" "commit_types feat;fix" "base_branch a;b"; do
  set -- $pair
  sh "$guard" set "$1" "$2" >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL set accepts $1 $2"; } || pass=$((pass + 1))
done
cfg '{"merge_method":"rebase","commit_types":"feat,fix","commit_scope":"optional","base_branch":"develop"}'
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"merge=rebase"*"types=feat,fix"*"scope=optional"*"base=develop"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL session line misses the repo flow: $out" ;; esac
cfg '{"workflow":"auto"}'
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard")"
case "$out" in *"merge="*|*"types="*|*"scope="*|*"base="*) fail=$((fail + 1)); echo "FAIL session line shows the defaults: $out" ;; *) pass=$((pass + 1)) ;; esac
cfg '{}'

# the gate is recorded per commit: ok at the same HEAD, stale after a commit, an edit, or with no record
g="$tmp/gate"
mkdir -p "$g" && git -C "$g" init -q && git -C "$g" config user.email t@t && git -C "$g" config user.name t
printf 'a\n' > "$g/a.txt" && git -C "$g" add a.txt && git -C "$g" commit -qm "feat(a): add a"
gate() { CLAUDE_PROJECT_DIR=$g sh "$guard" gate "$@"; }
[ "$(gate check)" = stale ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate check with no record: $(gate check)"; }
gate run true >/dev/null
[ "$(gate check)" = ok ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate check after pass: $(gate check)"; }
printf 'b\n' >> "$g/a.txt"
[ "$(gate check)" = stale ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate check after an edit: $(gate check)"; }
git -C "$g" checkout -q a.txt
[ "$(gate check)" = ok ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate check after the edit is undone: $(gate check)"; }
printf 'b\n' >> "$g/a.txt" && git -C "$g" commit -qam "feat(a): add b"
[ "$(gate check)" = stale ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate check after a commit: $(gate check)"; }
[ "$(git -C "$g" status --porcelain)" = "" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate record is not ignored: $(git -C "$g" status --porcelain)"; }
n="$tmp/nogit"
mkdir -p "$n"
[ "$(CLAUDE_PROJECT_DIR=$n sh "$guard" gate check)" = stale ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate check outside git"; }
CLAUDE_PROJECT_DIR=$n sh "$guard" gate run true >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL gate run outside git"; } || pass=$((pass + 1))
# a failing gate records nothing and its exit code comes back, a gate on a dirty tree is refused, and a missing command is an error
gate run sh -c 'exit 3' >/dev/null 2>&1; [ $? -eq 3 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate run does not return the exit code"; }
[ "$(gate check)" = stale ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL a failing gate left a record: $(gate check)"; }
gate run true >/dev/null && [ "$(gate check)" = ok ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL gate run true did not record"; }
printf 'c\n' >> "$g/a.txt"
gate run true >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL gate run on a dirty tree"; } || pass=$((pass + 1))
git -C "$g" checkout -q a.txt
gate run no-such-command-here >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL gate run of a missing command"; } || pass=$((pass + 1))
gate pass >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL gate pass still exists"; } || pass=$((pass + 1))

# the Codex hook entry (--client codex): apply_patch paths go through the file rules, and an ask is a refusal, Codex has no prompt
expect_codex() {
  local name="$1" want="$2" json="$3" got
  printf '%s' "$json" | sh "$guard" --client codex >/dev/null 2>&1
  got=$?
  if [ "$got" -eq "$want" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $name: want $want got $got"; fi
}
patch_json() { jq -nc --arg c "$1" '{tool_name:"apply_patch",tool_input:{command:$c}}'; }
cfg '{"protected":"db/migrations/**"}'
expect_codex "codex patch to a protected path is refused" 2 "$(patch_json "$(printf '*** Begin Patch\n*** Update File: db/migrations/001.sql\n@@\n-a\n+b\n*** End Patch')")"
cfg '{}'
expect_codex "codex patch to a source file passes" 0 "$(patch_json "$(printf '*** Begin Patch\n*** Add File: src/a.go\n+x\n*** End Patch')")"
expect_codex "codex patch with an em dash is refused" 2 "$(patch_json "$(printf '*** Begin Patch\n*** Add File: src/a.md\n+a \xe2\x80\x94 b\n*** End Patch')")"
cfg '{"workflow":"ask"}'
expect_codex "codex ask maps to local and refuses a push" 2 "$(bash_json 'git push origin feat/a')"
cfg '{"workflow":"auto"}'
expect_codex "codex auto pushes" 0 "$(bash_json 'git push origin feat/a')"
cfg '{"workflow":"local"}'
expect_codex "codex local never pushes" 2 "$(bash_json 'git push origin feat/a')"
expect_codex "codex subagent spawn is never blocked" 0 '{"tool_name":"spawn_agent","tool_input":{}}'

# Command Code: --client commandcode reads its tool names and returns the SessionStart context as JSON
expect_cc() {
  local name="$1" want="$2" json="$3" got
  printf '%s' "$json" | sh "$guard" --client commandcode >/dev/null 2>&1
  got=$?
  if [ "$got" -eq "$want" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $name: want $want got $got"; fi
}
cfg '{"workflow":"local"}'
expect_cc "commandcode local never pushes" 2 '{"tool_name":"shell_command","tool_input":{"command":"git push origin feat/a"}}'
cfg '{"workflow":"ask"}'
expect_cc "commandcode ask maps to local and refuses a push" 2 '{"tool_name":"shell_command","tool_input":{"command":"git push origin feat/a"}}'
cfg '{"workflow":"auto"}'
expect_cc "commandcode auto pushes" 0 '{"tool_name":"shell_command","tool_input":{"command":"git push origin feat/a"}}'
cfg '{}'
expect_cc "commandcode write em dash" 2 '{"tool_name":"write_file","tool_input":{"file_path":"a.md","content":"a — b"}}'
expect_cc "commandcode edit new_value em dash" 2 '{"tool_name":"edit_file","tool_input":{"file_path":"a.md","old_value":"a","new_value":"a — b"}}'
expect_cc "commandcode clean write" 0 '{"tool_name":"write_file","tool_input":{"file_path":"a.md","content":"a, b"}}'
cfg '{"protected":"db/migrations/**"}'
expect_cc "commandcode protected path" 2 '{"tool_name":"write_file","tool_input":{"file_path":"db/migrations/001.sql","content":"x"}}'
cfg '{}'
out="$(printf '{"hook_event_name":"SessionStart"}' | sh "$guard" --client commandcode)"
case "$out" in *'"hookEventName": "SessionStart"'*'"additionalContext"'*"workflow="*"phase="*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL commandcode session JSON: $out" ;; esac
x="$tmp/ccproj"
mkdir -p "$x" && git -C "$x" init -q
out="$(printf '{"hook_event_name":"SessionStart"}' | env -u CLAUDE_PROJECT_DIR COMMANDCODE_PROJECT_DIR="$x" sh "$guard" --client commandcode)"
case "$out" in *"first run"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL commandcode project dir: $out" ;; esac
out="$(sh "$guard" set agents commandcode)"
case "$out" in "agents=commandcode") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL set agents commandcode: $out" ;; esac
cfg '{}'

# a PR review, a review reply, or any gh api write follows the workflow mode, a read of PR comments does not
cfg '{"workflow":"local"}'
expect "local refuses a PR review" 2 "$(bash_json 'gh pr review 5 --comment --body "looks fine"')"
expect "local refuses a review reply" 2 "$(bash_json 'gh api -X POST repos/o/r/pulls/5/comments/9/replies -f body=ok')"
expect "local allows reading PR comments" 0 "$(bash_json 'gh api repos/o/r/pulls/5/comments')"
cfg '{"workflow":"ask"}'
expect "ask maps to local and refuses a PR review" 2 "$(bash_json 'gh pr review 5 --approve')"
cfg '{"workflow":"auto"}'
expect "auto posts a PR review" 0 "$(bash_json 'gh pr review 5 --comment --body "ok"')"
cfg '{}'

# the saved answers: the agent the user runs dotagent with is one of four values
cfg '{}'
out="$(sh "$guard" set agents codex)"
case "$out" in "agents=codex") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL set agents: $out" ;; esac
sh "$guard" set agents cursor >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL agents accepts an unknown value"; } || pass=$((pass + 1))
cfg '{}'

# a run has a start, progress, a stall signal, and one stop reason; a fresh session keeps it
r="$tmp/run"
mkdir -p "$r/docs" && git -C "$r" init -q && git -C "$r" config user.email t@t && git -C "$r" config user.name t
printf 'a\n' > "$r/a.txt" && git -C "$r" add a.txt && git -C "$r" commit -qm "feat(a): add a"
printf '# TODO: x\n\n## PR 1: feat(a): add a\n\n- [ ] 1.1 `feat(a): add a`. x.\n\ndone:\n' > "$r/docs/TODO.md"
run() { CLAUDE_PROJECT_DIR=$r sh "$guard" "$@"; }
out="$(run state)"
case "$out" in *"run=none"*"left=1"*"stalled=no"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL state before a run: $out" ;; esac
out="$(run start "ship the a change")"
case "$out" in "start=ship the a change") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL start: $out" ;; esac
line="$(tail -1 "$r/.dotagent/runs.jsonl")"
case "$line" in *'"v": 1'*'"run":'*'"start": "ship the a change"'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL versioned start event: $line" ;; esac
out="$(run state)"
case "$out" in *"run=active"*"reason=-"*"left=1"*"stalled=no"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL state after start: $out" ;; esac
out="$(run progress 1.1)"
case "$out" in "progress=moved") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL first progress: $out" ;; esac
line="$(tail -1 "$r/.dotagent/runs.jsonl")"
case "$line" in *'"kind": "moved"'*'"same": 0'*'"phase":'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL versioned progress event: $line" ;; esac
out="$(run progress 1.1)"
case "$out" in "progress=same") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL a repeat progress: $out" ;; esac
line="$(tail -1 "$r/.dotagent/runs.jsonl")"
case "$line" in *'"kind": "same"'*'"same": 1'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL same progress event: $line" ;; esac
out="$(run progress 1.1)"
out="$(run state)"
case "$out" in *"progress=3"*"same=2"*"stalled=no"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL pivot signal: $out" ;; esac
out="$(run progress 1.1)"
out="$(run progress 1.1)"
out="$(run state)"
case "$out" in *"progress=5"*"same=4"*"stalled=yes"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL stall signal: $out" ;; esac
run stop nope >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL stop accepts an unknown reason"; } || pass=$((pass + 1))
out="$(run stop no-progress "four same rows after one pivot")"
case "$out" in "stop=no-progress") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL stop: $out" ;; esac
line="$(tail -1 "$r/.dotagent/runs.jsonl")"
case "$line" in *'"stop": "no-progress"'*'"left":'*'"same":'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL versioned stop event: $line" ;; esac
out="$(run state)"
case "$out" in *"run=stopped"*"reason=no-progress"*"stalled=yes"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL stopped state: $out" ;; esac
run progress 1.1 >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL progress resumes a stopped run"; } || pass=$((pass + 1))
out="$(printf '{"hook_event_name":"SessionStart"}' | CLAUDE_PROJECT_DIR=$r sh "$guard")"
case "$out" in *"stop=no-progress"*"stopped: no-progress"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL session keeps the stop: $out" ;; esac
out="$(run state)"
case "$out" in *"run=stopped"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL a session dropped the run state: $out" ;; esac
printf '{"tool_name":"Agent","tool_input":{"subagent_type":"reviewer"}}' | CLAUDE_PROJECT_DIR=$r sh "$guard" >/dev/null
out="$(run receipt)"
case "$out" in "subagents: reviewer 1") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL receipt before a session: $out" ;; esac
printf '{"hook_event_name":"SessionStart"}' | CLAUDE_PROJECT_DIR=$r sh "$guard" >/dev/null
out="$(run receipt)"
case "$out" in "subagents: none") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL receipt does not reset inside a run: $out" ;; esac
run start continue >/dev/null
out="$(run state)"
case "$out" in *"run=active"*"reason=-"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL continue clears the stop: $out" ;; esac
printf '# TODO: x\n\n## PR 1: feat(a): add a\n\n- [x] 1.1 `feat(a): add a`. x.\n\ndone: https://x/1\n' > "$r/docs/TODO.md"
out="$(run progress 1.1)"
case "$out" in "progress=moved") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL a tick is progress: $out" ;; esac
out="$(run state)"
case "$out" in *"left=0"*"next=\"none\""*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL state after the last PR: $out" ;; esac
run progress 1.1 >/dev/null 2>&1 || true
printf '# TODO: x\n\n## log\n\n| when | unit | decision | evidence | result |\n|---|---|---|---|---|\n| 2026-01-01T10:00Z | 1.1 | add the filter | commit 1a2b3c4 | done |\n' > "$r/docs/TODO.md"
out="$(run log)"
header="$(printf 'when\tunit\tdecision\tevidence\tresult')"
row="$(printf '2026-01-01T10:00Z\t1.1\tadd the filter\tcommit 1a2b3c4\tdone')"
case "$out" in *"$header"*"$row"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL log TSV: $out" ;; esac
out="$(run stop regression "the watch failed")"
case "$out" in "stop=regression") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL regression stop: $out" ;; esac
out="$(run decision 1.1 "add the filter" "the leak" "commit 1a2b3c4" done)"
case "$out" in "decision=add the filter") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL decision: $out" ;; esac
out="$(run log)"
decision_row="$(printf '1.1\tadd the filter\tcommit 1a2b3c4\tdone')"
case "$out" in *"when	unit	decision	evidence	result"*"$decision_row"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL log from events: $out" ;; esac
printf '{"tool_name":"Agent","tool_input":{"subagent_type":"reviewer"},"session_id":"s1"}' | CLAUDE_PROJECT_DIR=$r sh "$guard" >/dev/null
line="$(tail -1 "$r/.dotagent/runs.jsonl")"
case "$line" in *'"session": "s1"'*'"agent": "reviewer"'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL session on the spawn event: $line" ;; esac

# a stop recorded before a start is still visible: a fresh process can die before it begins
s="$tmp/stopnostart"
mkdir -p "$s" && git -C "$s" init -q
out="$(CLAUDE_PROJECT_DIR=$s sh "$guard" stop needs-human "the process died before start")"
case "$out" in "stop=needs-human") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL stop without a start: $out" ;; esac
out="$(CLAUDE_PROJECT_DIR=$s sh "$guard" state)"
case "$out" in *"run=stopped"*"reason=needs-human"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL a lone stop is invisible: $out" ;; esac
out="$(printf '{"hook_event_name":"SessionStart"}' | CLAUDE_PROJECT_DIR=$s sh "$guard")"
case "$out" in *"stop=needs-human"*"stopped: needs-human"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL a lone stop is not announced: $out" ;; esac

# the stop hook: an active run keeps the turn going, a stalled block lets it end, a stop or a keep_going off releases it
stop_out() { printf '%s' "$1" | sh "$guard" 2>/dev/null; }
stop_json() { jq -nc --argjson a "$1" '{hook_event_name:"Stop",stop_hook_active:$a}'; }
blocks() { case "$1" in *'"decision": "block"'*) return 0 ;; *) return 1 ;; esac; }
cfg '{}'
rm -f "$tmp/proj/.dotagent/runs.jsonl"
blocks "$(stop_out "$(stop_json false)")" && { fail=$((fail + 1)); echo "FAIL stop with no run blocks"; } || pass=$((pass + 1))
printf '# TODO: x\n\n## PR 1: feat(a): add a\nbranch: feat/a\n\n- [ ] 1.1 `feat(a): add a`. x.\n\ndone:\n' > "$tmp/proj/docs/TODO.md"
sh "$guard" start "add a" >/dev/null
out="$(stop_out "$(stop_json false)")"
blocks "$out" && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL an active run with unfinished work does not block: $out"; }
case "$out" in *"PR(s) left"*"next unit"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL the block does not name the next step: $out" ;; esac
out="$(stop_out "$(stop_json true)")"
blocks "$out" && { fail=$((fail + 1)); echo "FAIL the same state blocks twice: $out"; } || pass=$((pass + 1))
case "$(sh "$guard" state)" in *"run=stopped"*"reason=paused"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL a turn that ends with no change is not paused: $(sh "$guard" state)" ;; esac
sh "$guard" start continue >/dev/null
sh "$guard" stop user "paused by the user" >/dev/null
blocks "$(stop_out "$(stop_json false)")" && { fail=$((fail + 1)); echo "FAIL a user stop still blocks"; } || pass=$((pass + 1))
sh "$guard" start continue >/dev/null
printf '# TODO: x\n\n## PR 1: feat(a): add a\nbranch: feat/a\n\n- [x] 1.1 `feat(a): add a`. x.\n\ndone: https://example.test/pull/1\n' > "$tmp/proj/docs/TODO.md"
out="$(stop_out "$(stop_json false)")"
case "$out" in *"stop done"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL all PRs ticked does not ask for stop done: $out" ;; esac
cfg '{"keep_going":"off"}'
blocks "$(stop_out "$(stop_json false)")" && { fail=$((fail + 1)); echo "FAIL keep_going off still blocks"; } || pass=$((pass + 1))
cfg '{}'
out="$(sh "$guard" set keep_going off)"
case "$out" in "keep_going=off") pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL set keep_going: $out" ;; esac
sh "$guard" set keep_going maybe >/dev/null 2>&1 && { fail=$((fail + 1)); echo "FAIL keep_going accepts a wrong value"; } || pass=$((pass + 1))
cfg '{}'
rm -f "$tmp/proj/.dotagent/runs.jsonl"

# explain prints the newest run as a timeline: the start, the stop, and the reason
cfg '{}'
rm -f "$tmp/proj/.dotagent/runs.jsonl"
sh "$guard" start "explain check" >/dev/null
sh "$guard" stop user "paused for a check" >/dev/null
out="$(sh "$guard" explain)"
case "$out" in *"start"*"explain check"*"stop"*"user: paused for a check"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL explain: $out" ;; esac
rm -f "$tmp/proj/.dotagent/runs.jsonl"
out="$(sh "$guard" explain)"
case "$out" in *"no run recorded yet"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL explain without a log: $out" ;; esac

# a compaction is recorded in the run, so explain shows it
cfg '{}'
rm -f "$tmp/proj/.dotagent/runs.jsonl"
sh "$guard" start "compact check" >/dev/null
printf '{"hook_event_name":"PreCompact","trigger":"auto"}' | sh "$guard" >/dev/null 2>&1
out="$(sh "$guard" explain)"
case "$out" in *"compact"*"auto compaction"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL compaction not in explain: $out" ;; esac
rm -f "$tmp/proj/.dotagent/runs.jsonl"

# antigravity client: camelCase input, workspacePaths precedence, tool args (including null), subagent receipt, Stop lifecycle
cfg '{"protected":"db/**"}'
out="$(printf '{"hookEventName":"SessionStart","workspacePaths":["%s"],"cwd":"/tmp/wrong","conversationId":"agy-1"}' "$tmp/proj" | sh "$guard" --client antigravity)"
case "$out" in *'"injectSteps"'*'"systemMessage"'*'[dotagent]'*'run_sh='*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity SessionStart: $out" ;; esac
out="$(printf '{"hookEventName":"PreToolUse","workspacePaths":["%s"],"toolCall":{"id":"1","name":"run_command","args":{"CommandLine":"git commit -m wip"}}}' "$tmp/proj" | sh "$guard" --client antigravity)"
case "$out" in *'"decision": "deny"'*|*'"decision":"deny"'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity PreToolUse deny: $out" ;; esac
out="$(printf '{"hookEventName":"PreToolUse","workspacePaths":["%s"],"toolCall":{"id":"2","name":"write_file","args":{"Path":"db/x.sql","Content":null}}}' "$tmp/proj" | sh "$guard" --client antigravity)"
case "$out" in *'"decision": "deny"'*|*'"decision":"deny"'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity write_file protected: $out" ;; esac
out="$(printf '{"hookEventName":"PreToolUse","workspacePaths":["%s"],"toolCall":{"id":"3","name":"edit_file","args":{"Path":"src/a.py","Replacement":null,"Edits":[{"Target":"x","Replacement":"a \xe2\x80\x94 b"}]}}}' "$tmp/proj" | sh "$guard" --client antigravity)"
case "$out" in *'"decision": "deny"'*|*'"decision":"deny"'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity edit_file em-dash: $out" ;; esac
out="$(printf '{"hookEventName":"PreToolUse","workspacePaths":["%s"],"toolCall":{"id":"4","name":"write_to_file","args":{"TargetFile":"src/b.py","CodeContent":"ok"}}}' "$tmp/proj" | sh "$guard" --client antigravity)"
[ -z "$out" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL antigravity write_to_file allow: $out"; }
out="$(printf '{"hookEventName":"PreToolUse","workspacePaths":["%s"],"toolCall":{"id":"5","name":"replace_file_content","args":{"TargetFile":"src/b.py","ReplacementContent":"a \xe2\x80\x94 b"}}}' "$tmp/proj" | sh "$guard" --client antigravity)"
case "$out" in *'"decision": "deny"'*|*'"decision":"deny"'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity replace_file_content em-dash: $out" ;; esac
out="$(printf '{"hookEventName":"PreToolUse","workspacePaths":["%s"],"toolCall":{"id":"6","name":"multi_replace_file_content","args":{"TargetFile":"src/b.py","ReplacementChunks":[{"ReplacementContent":null},{"ReplacementContent":"a \xe2\x80\x94 b"}]}}}' "$tmp/proj" | sh "$guard" --client antigravity)"
case "$out" in *'"decision": "deny"'*|*'"decision":"deny"'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity multi_replace_file_content em-dash: $out" ;; esac
printf '{"hookEventName":"PreToolUse","workspacePaths":["%s"],"toolCall":{"id":"7","name":"invoke_subagent","args":{"TypeName":"code-reviewer","Role":"reviewer"}}}' "$tmp/proj" | sh "$guard" --client antigravity >/dev/null
out="$(sh "$guard" receipt)"
case "$out" in *"reviewer 1"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity invoke_subagent receipt: $out" ;; esac
cfg '{}'
sh "$guard" phase plan >/dev/null
sh "$guard" start "agy stop check" >/dev/null
expect "run_start clears stale plan phase" 0 '{"tool_name":"Write","tool_input":{"file_path":"src/a.go","content":"x"}}'
out="$(printf '{"hookEventName":"Stop","workspacePaths":["%s"],"continuationActive":false,"fullyIdle":false}' "$tmp/proj" | sh "$guard" --client antigravity)"
case "$out" in *'"decision": "continue"'*|*'"decision":"continue"'*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity Stop fullyIdle=false: $out" ;; esac
out="$(printf '{"hookEventName":"Stop","workspacePaths":["%s"],"continuationActive":true,"fullyIdle":true}' "$tmp/proj" | sh "$guard" --client antigravity)"
[ -z "$out" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL antigravity Stop continuationActive=true unchanged: $out"; }
case "$(sh "$guard" state)" in *"run=stopped"*"reason=paused"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity Stop paused: $(sh "$guard" state)" ;; esac
sh "$guard" start continue >/dev/null
printf '{"hookEventName":"Stop","workspacePaths":["%s"],"terminationReason":"USER_CANCELED"}' "$tmp/proj" | sh "$guard" --client antigravity >/dev/null
case "$(sh "$guard" state)" in *"run=stopped"*"reason=user"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity USER_CANCELED: $(sh "$guard" state)" ;; esac
sh "$guard" start continue >/dev/null
printf '{"hookEventName":"Stop","workspacePaths":["%s"],"terminationReason":"MAX_TOKEN_BUDGET_EXCEEDED"}' "$tmp/proj" | sh "$guard" --client antigravity >/dev/null
case "$(sh "$guard" state)" in *"run=stopped"*"reason=budget"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity MAX_TOKEN_BUDGET_EXCEEDED: $(sh "$guard" state)" ;; esac
sh "$guard" start continue >/dev/null
printf '{"hookEventName":"Stop","workspacePaths":["%s"],"terminationReason":"ERROR","error":"boom"}' "$tmp/proj" | sh "$guard" --client antigravity >/dev/null
case "$(sh "$guard" state)" in *"run=stopped"*"reason=error"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL antigravity ERROR: $(sh "$guard" state)" ;; esac
rm -f "$tmp/proj/.dotagent/runs.jsonl" "$tmp/proj/.dotagent/runs.log"

# verbose human-readable tracker log (runs.log) and Windows backslash path normalization
sh "$guard" start "trace log check" >/dev/null
printf '{"hookEventName":"PreToolUse","workspacePaths":["%s"],"toolCall":{"id":"8","name":"write_file","args":{"Path":"src\\\\win.py","Content":"ok"}}}' "$tmp/proj" | sh "$guard" --client antigravity >/dev/null
[ -f "$tmp/proj/.dotagent/runs.log" ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL runs.log not created"; }
grep -q "START" "$tmp/proj/.dotagent/runs.log" && grep -q "write_file path=src/win.py" "$tmp/proj/.dotagent/runs.log" && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL runs.log missing verbose lines"; }
rm -f "$tmp/proj/.dotagent/runs.jsonl" "$tmp/proj/.dotagent/runs.log"

echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
