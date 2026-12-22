import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

// CFML engines can serialize struct keys with different casing. Preserve values verbatim.
function field(record, name) {
  const keys = Object.keys(record).filter(key => key.toLowerCase() === name.toLowerCase());
  if (keys.length !== 1) throw new Error('Invalid TestBox field ' + name);
  return record[keys[0]];
}

function rows(record, name) {
  const value = field(record, name);
  if (!Array.isArray(value)) throw new Error('Expected TestBox array ' + name);
  return value;
}

const inventory = JSON.parse(readFileSync(
  new URL('../../test-harness/tests/resources/mustache-spec-inventory.json', import.meta.url)
));

export function verify(report) {
  const expected = new Map();
  const bundles = new Map();
  for (const [group, count] of [['core', 136], ['optional', 58]]) {
    const names = Object.values(inventory[group]).flat();
    if (names.length !== count || new Set(names).size !== count) {
      throw new Error('Invalid Mustache inventory for ' + group);
    }
    for (const [category, identities] of Object.entries(inventory[group])) {
      const path = 'tests.specs.unit.mustache.' + category.replaceAll('-', '') + 'spec';
      bundles.set(path, new Set(identities));
      for (const name of identities) expected.set(name, 0);
    }
  }
  if (expected.size !== 194 || bundles.size !== 9) throw new Error('Invalid Mustache inventory');

  const problems = [];
  for (const bundle of rows(report, 'bundleStats')) {
    const identities = bundles.get(field(bundle, 'path').toLowerCase());
    if (identities) visit(rows(bundle, 'suiteStats'), identities);
  }

  function visit(suites, identities) {
    for (const suite of suites) {
      visit(rows(suite, 'suiteStats'), identities);
      for (const spec of rows(suite, 'specStats')) {
        const name = field(spec, 'name');
        const status = field(spec, 'status');
        const labels = field(spec, 'labels');
        if (!identities.has(name)) {
          problems.push('unexpected ' + name);
          continue;
        }
        if (!Array.isArray(labels) || !labels.includes(name)) {
          problems.push('invalid label for ' + name);
        }
        if (status !== 'Passed') problems.push(status + ' ' + name);
        else if (field(spec, 'skip') !== false) problems.push('skipped ' + name);
        expected.set(name, expected.get(name) + 1);
      }
    }
  }
  for (const [name, occurrences] of expected) {
    if (!occurrences) problems.push('missing ' + name);
    if (occurrences > 1) problems.push('duplicate ' + name);
  }
  if (problems.length) throw new Error(problems.join('\n'));
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [, , file, target] = process.argv;
  try {
    verify(JSON.parse(readFileSync(file, 'utf8')));
    console.log(target + ' passed 136 core and 58 optional Mustache examples exactly once.');
  } catch (error) {
    console.error(target + ' Mustache verification failed\n' + error.message);
    process.exitCode = 1;
  }
}
