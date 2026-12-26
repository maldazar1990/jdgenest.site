'use strict';

// The hook records Git paths and filesystem metadata only, never file contents.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const { spawnSync } = require('node:child_process');

function git(root, args, allowFailure = false) {
  const result = spawnSync('git', ['--no-optional-locks', ...args], {
    cwd: root, encoding: 'utf8', maxBuffer: 4 * 1024 * 1024,
    windowsHide: true,
  });
  if (result.error || result.status !== 0) {
    if (allowFailure) return null;
    throw new Error('git inaccessible');
  }
  return result.stdout;
}

function relevant(file) {
  const f = file.replace(/\\/g, '/');
  if (/^(?:docs\/|\.agents\/|\.codex\/|code\/(?:tests|vendor|node_modules|storage|public\/build)\/)/.test(f)) return false;
  if (/(?:^|\/)\.env(?:\.|$)/.test(f) && f !== '.env.example') return false;
  if (/^environnement\/(?:docs\/|scripts\/test-)/.test(f)) return false;
  return /^(?:jdgenest\.(?:sh|ps1)|docker-compose\.yml|\.env\.example)$/.test(f)
    || /^environnement\/(?:scripts|config)\//.test(f)
    || /^environnement\/(?:Dockerfile(?:\.dockerignore)?|[^/]+\.ya?ml)$/.test(f)
    || /^code\/(?:app|routes|config|database\/migrations|resources)\//.test(f)
    || /^code\/(?:composer\.(?:json|lock)|package\.json|pnpm-lock\.yaml|vite\.config\.js)$/.test(f)
    || /^\.github\/workflows\//.test(f);
}

function metadataFor(root, file) {
  try {
    const stat = fs.lstatSync(path.join(root, file));
    return `${stat.size}:${stat.mtimeMs}:${stat.mode}`;
  } catch (error) {
    if (error.code === 'ENOENT') return 'absent';
    throw error;
  }
}

function snapshot(root) {
  const head = git(root, ['rev-parse', '--verify', 'HEAD'], true)?.trim() || '';
  const records = git(root, ['status', '--porcelain=v1', '-z', '--untracked-files=all']).split('\0');
  const files = {};
  for (let i = 0; i < records.length; i++) {
    const record = records[i];
    if (!record || record.length < 4) continue;
    const status = record.slice(0, 2);
    const file = record.slice(3);
    if (/[RC]/.test(status)) i++; // porcelain -z includes a second rename path.
    if (!relevant(file)) continue;
    files[file] = metadataFor(root, file);
  }
  return { head, files };
}

function changedSince(root, before, after) {
  const names = new Set([...Object.keys(before.files), ...Object.keys(after.files)]);
  for (const name of names) {
    if (!(name in before.files)) return true;
    if (before.files[name] !== metadataFor(root, name)) return true;
  }
  if (before.head !== after.head && after.head) {
    const args = before.head
      ? ['diff', '--name-only', '-z', before.head, after.head, '--']
      : ['diff-tree', '--no-commit-id', '--name-only', '-r', '--root', '-z', after.head];
    return git(root, args).split('\0').some(name => relevant(name)
      && (!(name in before.files) || before.files[name] !== metadataFor(root, name)));
  }
  return false;
}

function main() {
  const input = JSON.parse(fs.readFileSync(0, 'utf8'));
  if (!input.session_id || !input.turn_id || !input.cwd) return {};
  const root = git(input.cwd, ['rev-parse', '--show-toplevel']).trim();
  const key = crypto.createHash('sha256').update(JSON.stringify([root, input.session_id, input.turn_id])).digest('hex');
  const state = path.join(os.tmpdir(), `jdgenest-doc-hook-${key}.json`);
  if (input.hook_event_name === 'UserPromptSubmit') {
    fs.writeFileSync(state, JSON.stringify(snapshot(root)), { mode: 0o600, flag: 'wx' });
    return {};
  }
  if (input.hook_event_name === 'Interrupt') {
    try { fs.unlinkSync(state); } catch (error) { if (error.code !== 'ENOENT') throw error; }
    return {};
  }
  if (input.hook_event_name !== 'Stop') return {};
  let before;
  try { before = JSON.parse(fs.readFileSync(state, 'utf8')); }
  catch (error) { if (error.code === 'ENOENT') return {}; throw error; }
  fs.unlinkSync(state);
  if (input.stop_hook_active) return {};
  if (!changedSince(root, before, snapshot(root))) return {};
  return {
    decision: 'block',
    reason: "Des fichiers susceptibles d'affecter la documentation ont changé pendant ce tour. Vérifie les sources et la documentation locale pertinente ; mets-la à jour si le comportement, la configuration ou les commandes ont changé. Si aucune modification documentaire n'est nécessaire, indique-le. Respecte les instructions explicites de l'utilisateur, préserve les autres modifications et ne lance ni commit ni publication sans autorisation."
  };
}

try {
  process.stdout.write(`${JSON.stringify(main())}\n`);
} catch (_) {
  process.stdout.write(`${JSON.stringify({ systemMessage: 'Hook documentaire indisponible : vérifier manuellement la documentation pertinente.' })}\n`);
}
