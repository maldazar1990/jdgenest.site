'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const hook = path.resolve(__dirname, '../../.codex/hooks/docs-sync.cjs');
const config = JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../.codex/hooks.json'), 'utf8'));
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'jdgenest-hook-test-'));
const root = path.join(tmp, 'projet avec espaces');
fs.mkdirSync(path.join(root, 'code', 'app'), { recursive: true });
fs.mkdirSync(path.join(root, 'docs'), { recursive: true });

function run(command, args, input) {
  const result = spawnSync(command, args, { cwd: root, encoding: 'utf8', input, windowsHide: true });
  assert.equal(result.status, 0, `${command}: ${result.stderr}`);
  return result.stdout;
}
function git(...args) { return run('git', args); }
function event(turn, name, extra = {}) {
  const input = { session_id: 'synthetic', turn_id: turn, hook_event_name: name, cwd: root, ...extra };
  return JSON.parse(run(process.execPath, [hook], JSON.stringify(input)));
}
function write(file, value) { fs.writeFileSync(path.join(root, file), value); }
function commit() {
  git('add', '--all');
  git('-c', 'user.name=Synthetic', '-c', 'user.email=synthetic@example.invalid', 'commit', '-qm', 'synthetic');
}

try {
  git('init', '-q');
  fs.mkdirSync(path.join(root, '.codex', 'hooks'), { recursive: true });
  fs.copyFileSync(hook, path.join(root, '.codex', 'hooks', 'docs-sync.cjs'));
  write('code/app/example.php', 'initial\n');
  write('docs/example.md', 'initial\n');
  commit();

  write('code/app/example.php', 'preexisting\n');
  event('unchanged', 'UserPromptSubmit');
  assert.deepEqual(event('unchanged', 'Stop'), {});

  event('doc-only', 'UserPromptSubmit');
  write('docs/example.md', 'documentation\n');
  assert.deepEqual(event('doc-only', 'Stop'), {});

  event('source', 'UserPromptSubmit');
  write('code/app/example.php', 'changed during turn\n');
  assert.equal(event('source', 'Stop').decision, 'block');
  assert.deepEqual(event('source', 'Stop', { stop_hook_active: true }), {});

  event('secret', 'UserPromptSubmit');
  write('.env', 'SYNTHETIC_ONLY=not-for-output\n');
  assert.deepEqual(event('secret', 'Stop'), {});
  fs.unlinkSync(path.join(root, '.env'));

  event('new', 'UserPromptSubmit');
  write('code/app/new.php', 'new source\n');
  assert.equal(event('new', 'Stop').decision, 'block');

  event('preexisting-commit', 'UserPromptSubmit');
  commit();
  assert.deepEqual(event('preexisting-commit', 'Stop'), {});

  event('new-commit', 'UserPromptSubmit');
  write('code/app/example.php', 'committed during turn\n');
  commit();
  assert.equal(event('new-commit', 'Stop').decision, 'block');

  event('interrupt', 'UserPromptSubmit');
  assert.deepEqual(event('interrupt', 'Interrupt'), {});
  assert.deepEqual(event('interrupt', 'Stop'), {});

  const command = config.hooks.UserPromptSubmit[0].hooks[0].command;
  const payload = JSON.stringify({ session_id: 'synthetic', turn_id: 'command', hook_event_name: 'UserPromptSubmit', cwd: root });
  const configured = spawnSync(command, { cwd: root, input: payload, encoding: 'utf8', shell: true, windowsHide: true });
  assert.equal(configured.status, 0, configured.stderr);
  assert.deepEqual(JSON.parse(configured.stdout), {});
  assert.deepEqual(event('command', 'Interrupt'), {});
  if (process.platform === 'win32') {
    const psPayload = JSON.stringify({ session_id: 'synthetic', turn_id: 'powershell', hook_event_name: 'UserPromptSubmit', cwd: root });
    const powershell = spawnSync('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', command], {
      cwd: root, input: psPayload, encoding: 'utf8', windowsHide: true,
    });
    assert.equal(powershell.status, 0, powershell.stderr);
    assert.deepEqual(JSON.parse(powershell.stdout), {});
    assert.deepEqual(event('powershell', 'Interrupt'), {});
  }
  console.log('Hook documentaire : scénarios synthétiques réussis.');
} finally {
  const resolved = fs.realpathSync(tmp);
  const tempRoot = fs.realpathSync(os.tmpdir());
  assert.ok(resolved.startsWith(`${tempRoot}${path.sep}jdgenest-hook-test-`));
  fs.rmSync(resolved, { recursive: true, force: true });
}
