// Checks the Codex plugin and marketplace at the repo root, and that they match the Claude Code plugin.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, existsSync } from 'node:fs'

const read = (path) => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8')

test('the root skill is the same file as the template setup copies', () => {
  assert.equal(read('skills/dotagent-ship/SKILL.md'), read('plugin/templates/.agents/skills/dotagent-ship/SKILL.md'))
})

test('the Codex plugin and the Claude Code plugin have the same version', () => {
  const codex = JSON.parse(read('.codex-plugin/plugin.json'))
  const claude = JSON.parse(read('plugin/.claude-plugin/plugin.json'))
  assert.equal(codex.name, 'dotagent')
  assert.equal(codex.version, claude.version)
  assert.match(claude.version, /^\d+\.\d+\.\d+$/)
})

test('the marketplace points at the root plugin, which has a manifest and a skill', () => {
  const market = JSON.parse(read('.agents/plugins/marketplace.json'))
  const entry = market.plugins.find((p) => p.name === 'dotagent')
  assert.ok(entry, 'dotagent entry present')
  assert.equal(entry.source.source, 'local')
  assert.equal(entry.source.path, './')
  assert.ok(existsSync(new URL('../.codex-plugin/plugin.json', import.meta.url)))
  assert.ok(existsSync(new URL('../skills/dotagent-ship/SKILL.md', import.meta.url)))
})

test('the Command Code hook file runs the guard with --client commandcode, on the tools Command Code names', () => {
  const hooks = JSON.parse(read('plugin/templates/.commandcode/settings.json'))
  const commands = Object.values(hooks.hooks).flat().flatMap((group) => group.hooks.map((h) => h.command))
  assert.ok(commands.length >= 2, 'no hook commands')
  for (const command of commands) {
    assert.ok(command.includes('.dotagent/run.sh'), `not the repo guard: ${command}`)
    assert.ok(command.includes('--client commandcode'), `no --client commandcode: ${command}`)
  }
  const matcher = hooks.hooks.PreToolUse[0].matcher
  for (const tool of ['shell_command', 'write_file', 'edit_file']) assert.ok(matcher.includes(tool), `matcher misses ${tool}`)
})

test('the root Codex hook file runs the guard with --client codex, on the tools Codex names', () => {
  const hooks = JSON.parse(read('hooks/hooks.json'))
  const commands = Object.values(hooks.hooks).flat().flatMap((group) => group.hooks.map((h) => h.command))
  assert.ok(commands.length >= 2, 'no hook commands')
  for (const command of commands) {
    assert.ok(command.includes('${PLUGIN_ROOT}/plugin/hooks/run.sh'), `not the plugin guard: ${command}`)
    assert.ok(command.endsWith('--client codex'), `no --client codex: ${command}`)
  }
  assert.ok(hooks.hooks.PreToolUse[0].matcher.split('|').includes('apply_patch'), 'PreToolUse does not match apply_patch')
  assert.ok(hooks.hooks.PreToolUse[0].matcher.split('|').includes('spawn_agent'), 'PreToolUse does not match spawn_agent')
})

test('the Antigravity plugin manifest and hooks use Antigravity schema and --client antigravity', () => {
  const manifest = JSON.parse(read('.antigravity-plugin/plugin.json'))
  const claude = JSON.parse(read('plugin/.claude-plugin/plugin.json'))
  assert.equal(manifest.name, 'dotagent')
  assert.equal(manifest.version, claude.version)
  for (const [path, prefix] of [['hooks.json', './plugin/hooks/run.sh'], ['plugin/templates/.agents/hooks.json', '.dotagent/run.sh']]) {
    const hooks = JSON.parse(read(path))
    const guard = hooks['dotagent-guard']
    assert.ok(guard, `${path} has no dotagent-guard`)
    assert.ok(guard.SessionStart[0].command.includes(prefix) && guard.SessionStart[0].command.includes('--client antigravity'), `${path} SessionStart misses --client antigravity`)
    assert.ok(guard.Stop[0].command.includes(prefix) && guard.Stop[0].command.includes('--client antigravity'), `${path} Stop misses --client antigravity`)
    const matcher = guard.PreToolUse[0].matcher.split('|')
    for (const tool of ['run_command', 'write_file', 'edit_file', 'invoke_subagent', 'swarm']) {
      assert.ok(matcher.includes(tool), `${path} PreToolUse misses ${tool}`)
    }
  }
  const agySkill = read('skills/dotagent/SKILL.md')
  assert.match(agySkill, /^name: dotagent$/m)
  assert.ok(!agySkill.includes('CLAUDE_SKILL_DIR'), 'skills/dotagent/SKILL.md should not use CLAUDE_SKILL_DIR')
  for (const ref of ['loop.md', 'verify.md', 'plan.md', 'merge.md', 'fanout.md', 'production.md']) {
    assert.ok(agySkill.includes(`references/${ref}`), `skills/dotagent/SKILL.md misses references/${ref}`)
    assert.equal(read(`skills/dotagent/references/${ref}`), read(`skills/dotagent-ship/references/${ref}`))
  }
  const agyReviewer = read('agents/reviewer.md')
  assert.match(agyReviewer, /^name: reviewer$/m)
  assert.match(agyReviewer, /^subagent: true$/m)
  assert.match(agyReviewer, /^mainAgent: false$/m)
})
