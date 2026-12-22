import { cpSync, readdirSync, writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { cpus, totalmem, release, platform } from 'node:os';
import { execFileSync } from 'node:child_process';
import { summarize } from './samples.mjs';

const [engine, port, root, revision] = process.argv.slice(2);
assert(['adobe', 'lucee', 'boxlang'].includes(engine) && port && root && revision,
  'Usage: node run.mjs <adobe|lucee|boxlang> <port> <temporary webroot> <revision>');
const git = (...args) => execFileSync('git', args, {encoding: 'utf8'}).trim();
const commit = git('rev-parse', revision + '^{commit}');
const files = git('ls-tree', '-r', '--name-only', commit + ':models').split('\n');
assert.deepEqual(readdirSync(root + '/models').sort(), files.toSorted(), 'Unexpected model files');
for (const file of files) {
  assert.equal(git('hash-object', '--no-filters', root + '/models/' + file),
    git('rev-parse', commit + ':models/' + file), 'Model differs from revision: ' + file);
}

const native = engine === 'boxlang';
const tag = native ? 'bx:script' : 'cfscript';
const json = native ? 'JSONSerialize' : 'serializeJSON';
const page = native ? 'bench.bxm' : 'bench.cfm';
cpSync(new URL('Benchmark.cfc.txt', import.meta.url), root + '/Benchmark.cfc');
writeFileSync(root + '/' + page, '<' + tag + '>writeOutput(' + json + '(new Benchmark().run()));</' + tag + '>');
const warmups = 2, samples = 7, iterations = 10;
const report = {
  commit, engine, node: process.version, platform: platform() + ' ' + release(),
  cpu: cpus()[0].model, ramBytes: totalmem(), cacheEntries: 200,
  warmups, samples, iterations, results: []
};

const prefix = '0123456789abcdef'.repeat(4096);
const fixtures = {
  small: n => ['Hello {{name}}!', 'Hello ' + n + '!'],
  large: n => [prefix + '{{name}}', prefix + n],
  dense: n => ['{{name}}'.repeat(128), n.repeat(128)],
  dotted: n => ['{{user.profile.name}}', n],
  sections: n => ['{{#teams}}{{#people}}{{name}};{{/people}}{{/teams}}', n + ';Bob;'],
  partial: n => ['{{>row}}', '<b>' + n + '</b>', {row: '<b>{{name}}</b>'}],
  inheritance: n => ['{{<layout}}{{$title}}{{name}}{{/title}}{{/layout}}', '<h1>' + n + '</h1>',
    {layout: '<h1>{{$title}}Default{{/title}}</h1>'}],
  lambda: n => ['{{#wrap}}Hello {{name}}{{/wrap}}', '[Hello ' + n + ']']
};

async function request(body) {
  const response = await fetch('http://127.0.0.1:' + port + '/' + page, {
    method: 'POST', headers: {'content-type': 'application/json'}, body: JSON.stringify(body)
  });
  const text = await response.text();
  if (!response.ok) throw Error(text.replace(/<[^>]*>/g, '').slice(0, 2000));
  return JSON.parse(text);
}

const median = values => values.includes(null) ? null : values.toSorted((a,b) => a-b)[Math.floor(values.length/2)];
async function measure(workload, mode, workers) {
  console.error(workload, mode);
  const concurrent = workers > 1;
  const options = {workload, mode, workers};
  const [version, java, heapBytes, processors] = await request({...options, action: 'setup'});
  Object.assign(report, {version, java, heapBytes, processors});
  const inputs = Array.from({length: concurrent ? workers : iterations}, (_, i) => {
    const name = 'Person' + i;
    const [source, expected, partials = {}] = fixtures[workload](name);
    const data = {name, user: {profile: {name}}, teams: [{people: [{name}, {name: 'Bob'}]}]};
    const label = mode === 'unrelated-warm' ? i + ':' : '';
    return {item: {source: label + source, data, partials}, expected: label + expected};
  });
  const items = inputs.map(x => x.item);
  if (mode === 'compiled') {
    assert.equal(await request({...options, action: 'prepare', source: items[0].source}), true);
  }
  const expected = inputs.map(x => x.expected);
  const render = items => request({...options, action: 'render', items});
  async function batch() {
    if (!concurrent) {
      const rows = await render(items);
      if (rows.length !== iterations) throw Error('Missing iterations');
      return rows.map((row, i) => summarize([row], [expected[i]]));
    }
    const timings = [];
    for (let i = 0; i < iterations; i++) {
      if (mode === 'identical-cold') await request({action: 'clear'});
      const rows = await Promise.all(items.map(item => render([item])));
      timings.push(summarize(rows.flat(), expected));
    }
    return timings;
  }
  // Validate every variant before collecting timings and prime all warm keys.
  await batch();
  for (let i = 0; i < warmups; i++) await batch();
  const ns = [], bytes = [];
  for (let i = 0; i < samples; i++) {
    const rows = await batch();
    ns.push(Math.round(rows.reduce((sum, row) => sum + row[0], 0) / iterations));
    bytes.push(rows.some(row => row[1] === null) ? null :
      Math.round(rows.reduce((sum, row) => sum + row[1], 0) / iterations));
  }
  report.results.push({...options, sourceChars: items[0].source.length, outputChars: expected[0].length,
    ns, medianNs: median(ns), bytes, medianBytes: median(bytes)});
}

for (const workload of Object.keys(fixtures)) {
  for (const mode of ['cold', 'warm', 'disabled']) await measure(workload, mode, 1);
}
for (const mode of ['identical-cold', 'unrelated-warm']) await measure('dense', mode, 4);
if (process.argv.includes('--compiled')) {
  for (const workload of Object.keys(fixtures)) {
    for (const mode of ['compile', 'compiled']) await measure(workload, mode, 1);
  }
}
console.log(JSON.stringify(report, null, 2));
