// Resolve Compose using synthetic values; no containers or project volumes are started.
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const project = path.resolve(__dirname, '../../..');
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'jdg-compose-config-'));
const fixture = path.join(temp, 'synthetic.env');
const expected = { DB_CONNECTION: 'mysql', DB_HOST: 'db', DB_PORT: '3306', REDIS_HOST: 'redis', REDIS_PORT: '6379' };
try {
  fs.writeFileSync(fixture, 'RELEASE=synthetic\nSITE_URL=http://example.invalid\n' + Object.keys(expected).map(key => `${key}=invalid`).join('\n') + '\n');
  const env = { ...process.env };
  for (const key of Object.keys(expected)) env[key] = 'invalid';
  const result = spawnSync('docker', ['compose', '--project-directory', project, '--env-file', fixture,
    '-p', 'synthetic-config', '-f', path.join(project, 'docker-compose.yml'),
    '-f', path.join(project, 'environnement/async.yml'), '-f', path.join(project, 'environnement/secrets-env.yml'),
    '--profile', 'worker', '--profile', 'scheduler',
    'config', '--format', 'json'], { cwd: project, env, encoding: 'utf8', timeout: 60000 });
  if (result.error || result.status !== 0) throw new Error(`Configuration Compose impossible : ${result.error || result.stderr}`);
  const config = JSON.parse(result.stdout);
  for (const service of ['site', 'worker', 'scheduler']) {
    for (const [key, value] of Object.entries(expected)) {
      if (config.services[service].environment[key] !== value) throw new Error(`${service} : ${key} incorrect`);
    }
  }
  console.log('Connexions internes fixes : site, worker et scheduler OK.');
} finally {
  const actual = fs.realpathSync(temp);
  if (!actual.startsWith(path.join(fs.realpathSync(os.tmpdir()), 'jdg-compose-config-'))) throw new Error('Nettoyage refusé.');
  fs.rmSync(actual, { recursive: true, force: true });
}
