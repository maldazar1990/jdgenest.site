// Synthetic Docker Desktop/Linux test: no project data or named volumes are used.
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const image = process.argv[2] || 'jdgenest-site:dev';
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'jdg-public-mount-'));
const publicDir = path.join(root, 'public with spaces');
const imagesDir = path.join(root, 'images source');
fs.mkdirSync(publicDir);
fs.mkdirSync(imagesDir);

function run(mount, command) {
  return spawnSync('docker', [
    'run', '--rm', '--network', 'none', '--user', '0:0', '--entrypoint', 'sh',
    '--mount', `type=bind,src=${publicDir},dst=/srv/site/public,readonly`,
    '--mount', mount, image, '-ec', command,
  ], { encoding: 'utf8', timeout: 60000 });
}

try {
  const volumeMount = 'type=volume,dst=/srv/site/public/images,volume-nocopy';
  const missing = run(volumeMount, 'true');
  if (missing.error || missing.status === 0 || !/read-only file system/i.test(missing.stderr)) {
    throw new Error(`Le point de montage absent ne produit pas l'erreur attendue : ${missing.error || missing.stderr}`);
  }
  fs.mkdirSync(path.join(publicDir, 'images'));
  const check = 'test -d /srv/site/public/images; if touch /srv/site/public/no-write 2>/dev/null; then exit 9; fi; touch /srv/site/public/images/synthetic';
  for (const mount of [volumeMount, `type=bind,src=${imagesDir},dst=/srv/site/public/images`]) {
    const result = run(mount, check);
    if (result.error || result.status !== 0) throw new Error(`Montage synthétique échoué : ${result.error || result.stderr}`);
  }
  if (fs.existsSync(path.join(publicDir, 'no-write')) || !fs.existsSync(path.join(imagesDir, 'synthetic'))) {
    throw new Error('Lecture seule ou montage du répertoire images incorrect.');
  }
  console.log('Montages synthétiques : point absent détecté, public en lecture seule, images accessibles en volume et bind.');
} finally {
  const temp = fs.realpathSync(os.tmpdir());
  const actual = fs.realpathSync(root);
  if (!actual.startsWith(path.join(temp, 'jdg-public-mount-'))) throw new Error('Nettoyage refusé : chemin temporaire inattendu.');
  fs.rmSync(actual, { recursive: true, force: true });
}
