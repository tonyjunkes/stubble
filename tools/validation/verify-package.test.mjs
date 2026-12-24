import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { cpSync, existsSync, mkdtempSync, readdirSync, realpathSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join, relative } from 'node:path';
import { after, before, describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

// Run from the repository root. Package the committed candidate, including development files,
// so that CommandBox itself must enforce box.json's distribution rules.
const root = mkdtempSync(join(tmpdir(), 'stubble-'));
const archive = join(root, 'stubble.zip');
const models = execFileSync('git', ['ls-tree', '--name-only', 'HEAD:models'], { encoding: 'utf8' })
  .trim().split('\n').filter(name => /^[\w]+\.cfc$/.test(name)).map(name => 'models/' + name);
const required = [
  'LICENSE', 'README.md', 'SKILL.md', 'ModuleConfig.cfc', 'box.json',
  'helpers/StubbleHelper.cfm', ...models,
].sort();

function verifyPackage(directory) {
  const files = readdirSync(directory, { recursive: true, withFileTypes: true })
    .filter(entry => !entry.isDirectory())
    .map(entry => relative(directory, join(entry.parentPath, entry.name)).replaceAll('\\', '/'));
  assert.deepEqual(files.sort(), required);
}

function install(app) {
  const cwd = join(root, app);
  cpSync(fileURLToPath(new URL('./consumers/' + app, import.meta.url)), cwd, { recursive: true });
  writeFileSync(join(cwd, 'box.json'), '{}');
  const box = (...args) => execFileSync('box', args, { cwd, stdio: 'inherit' });
  if (app === 'framework') box('install', 'coldbox@8.3.0+36', '--production');
  box('install', archive, '--production');
  const directory = join(cwd, 'modules', 'stubble');
  verifyPackage(directory);
  return { cwd, directory, box };
}

async function request({ box }, port) {
  const name = 'name=stubble-' + port + '-' + basename(root);
  try {
    box('server', 'start', name, 'port=' + port, 'cfengine=lucee@6', 'openBrowser=false', '--noSaveSettings');
    const response = await fetch('http://127.0.0.1:' + port + '/index.cfm');
    const body = await response.text();
    assert.equal(response.status, 200, body.slice(0, 3000));
    return JSON.parse(body);
  } finally {
    box('server', 'stop', name);
    box('server', 'forget', name, '--force');
  }
}

function verifySource(directory, actual, expected) {
  console.log('Loaded', actual);
  assert.equal(realpathSync(actual), join(realpathSync(directory), expected));
}

describe('Production installation', () => {
  let standalone;
  before(() => {
    execFileSync('git', ['archive', '--format=zip', '-o', archive, 'HEAD']);
    standalone = install('standalone');
  });
  after(() => rmSync(root, { recursive: true, force: true, maxRetries: 3 }));

  it('renders and reuses a compiled template without ColdBox', async () => {
    const app = standalone;
    assert.ok(!existsSync(join(app.cwd, 'coldbox')));
    assert.deepEqual(readdirSync(join(app.cwd, 'modules')), ['stubble']);
    const [renderer, compiled, ...output] = await request(app, 8636);
    verifySource(app.directory, renderer, 'models/Stubble.cfc');
    verifySource(app.directory, compiled, 'models/CompiledTemplate.cfc');
    assert.deepEqual(output, ['Welcome Ada', 'Hello Ada!', 'Hello Grace!']);
  });

  it('rejects missing guides, missing runtime code and leaked planning material', () => {
    const { directory } = standalone;
    for (const file of ['README.md', 'SKILL.md', 'models/Stubble.cfc']) {
      const path = join(directory, file);
      const removed = join(root, 'removed');
      renameSync(path, removed);
      try {
        assert.throws(() => verifyPackage(directory), assert.AssertionError);
      } finally {
        renameSync(removed, path);
      }
    }
    const leak = join(directory, 'PLAN.md');
    writeFileSync(leak, 'private');
    assert.throws(() => verifyPackage(directory), assert.AssertionError);
    rmSync(leak);
  });

  it('discovers the module and injects the configured singleton in ColdBox', async () => {
    const app = install('framework');
    const [descriptor, renderer, ...result] = await request(app, 8637);
    verifySource(app.directory, descriptor, 'ModuleConfig.cfc');
    verifySource(app.directory, renderer, 'models/Stubble.cfc');
    assert.deepEqual(result, [true, 3, 2, ['Stubble@stubble'], 'Hello ColdBox!']);
  });
});
