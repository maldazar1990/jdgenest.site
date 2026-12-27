'use strict';

// The MCP server runs only with synthetic secrets, SQLite in memory and no network.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');

const image = process.argv[2] || 'jdgenest-site:dev';
const request = [
  { jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2024-11-05', capabilities: {}, clientInfo: { name: 'synthetic-test', version: '1.0' } } },
  { jsonrpc: '2.0', method: 'notifications/initialized' },
  { jsonrpc: '2.0', id: 2, method: 'tools/list', params: {} },
].map(JSON.stringify).join('\n') + '\n';
const init = [
  'printf %s "base64:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=" > /run/secrets/app_key',
  'printf %s synthetic > /run/secrets/db_password',
  'printf %s synthetic > /run/secrets/redis_password',
  'exec sh /usr/local/bin/site-start php artisan boost:mcp',
].join('; ');
const args = [
  'run', '--rm', '-i', '--network', 'none', '--user', 'www-data',
  '--tmpfs', '/run/secrets:uid=33,gid=33,mode=0700',
  '--env', 'APP_ENV=local', '--env', 'DB_CONNECTION=sqlite', '--env', 'DB_DATABASE=:memory:',
  '--env', 'CACHE_STORE=array', '--env', 'SESSION_DRIVER=array', '--env', 'QUEUE_CONNECTION=sync',
  '--entrypoint', 'sh', image, '-ec', init,
];
const result = spawnSync('docker', args, { input: request, encoding: 'utf8', timeout: 30000, maxBuffer: 2 * 1024 * 1024, windowsHide: true });
if (result.error) throw result.error;
assert.equal(result.status, 0, `Boost MCP synthétique a échoué : ${result.stderr}`);
const replies = result.stdout.trim().split(/\r?\n/).filter(Boolean).map(line => JSON.parse(line));
assert.ok(replies.some(message => message.id === 1 && message.result && message.result.serverInfo), 'Réponse initialize absente.');
assert.ok(replies.some(message => message.id === 2 && Array.isArray(message.result?.tools)), 'Liste des outils absente.');
console.log('Boost MCP : initialisation et découverte synthétiques réussies.');
