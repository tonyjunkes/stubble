import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { verify } from './verify-http.mjs';

function fullRun() {
  const inventory = JSON.parse(readFileSync(new URL('../../test-harness/tests/resources/mustache-spec-inventory.json', import.meta.url)));
  const categories = { ...inventory.core, ...inventory.optional };
  return {
    bundleStats: Object.entries(categories).map(([category, names]) => ({
      path: 'tests.specs.unit.mustache.' + category.split('-').map(word => word[0].toUpperCase() + word.slice(1)).join('') + 'Spec',
      suiteStats: [{
        name: category, suiteStats: [],
        specStats: names.map(name => ({ name, labels: [name], status: 'Passed', skip: false })),
      }],
    })),
  };
}

test('all nine categories pass with both same-title inheritance examples', () => {
  assert.doesNotThrow(() => verify(fullRun()));
});

test('a duplicate cannot replace a missing identity at the same total', () => {
  const report = fullRun();
  const specs = report.bundleStats[0].suiteStats[0].specStats;
  specs[1] = specs[0];
  assert.throws(() => verify(report), /duplicate comments 1 - Inline.*missing comments 2 - Multiline/s);
});

for (const status of ['Skipped', 'Failed', 'Error']) {
  test(status + ' is not a pass', () => {
    const report = fullRun();
    report.bundleStats[0].suiteStats[0].specStats[0].status = status;
    assert.throws(() => verify(report), new RegExp(status + ' comments 1 - Inline'));
  });
}

test('an empty run reports missing identities from both groups', () => {
  assert.throws(() => verify({ bundleStats: [] }), /missing comments 1 .*missing lambdas 10 /s);
});

test('an unrelated bundle cannot stand in for an absent category', () => {
  const report = fullRun();
  report.bundleStats[0].path = 'tests.specs.unit.RenderSpec';
  assert.throws(() => verify(report), /missing comments 1 - Inline/);
});

test('an extra upstream example in a nested suite is rejected', () => {
  const report = fullRun();
  const suite = report.bundleStats[0].suiteStats[0];
  suite.suiteStats.push({ ...suite, suiteStats: [], specStats: [suite.specStats[0]] });
  assert.throws(() => verify(report), /duplicate comments 1 - Inline/);
});

test('malformed result arrays and mismatched labels fail closed', () => {
  for (const malformed of [null, {}, { bundleStats: {} }]) {
    assert.throws(() => verify(malformed));
  }
  const report = fullRun();
  report.bundleStats[0].suiteStats[0].specStats[0].labels = [];
  assert.throws(() => verify(report), /comments 1 - Inline/);
});

test('a new identity beyond the inventory fails', () => {
  const report = fullRun();
  const name = 'comments 13 - Extra';
  report.bundleStats[0].suiteStats[0].specStats.push({ name, labels: [name], status: 'Passed', skip: false });
  assert.throws(() => verify(report), /unexpected comments 13 - Extra/);
});

test('CFML reporter key casing does not change identity matching', () => {
  const report = fullRun();
  assert.doesNotThrow(() => verify({ BUNDLESTATS: report.bundleStats }));
});

test('a local regression in the Mustache package cannot replace the upstream bundle', () => {
  const report = fullRun();
  report.bundleStats[0].path = 'tests.specs.unit.mustache.RegressionSpec';
  assert.throws(() => verify(report), /missing comments 1 - Inline/);
});

test('a skipped flag contradicting a pass fails verification', () => {
  const report = fullRun();
  report.bundleStats[0].suiteStats[0].specStats[0].skip = true;
  assert.throws(() => verify(report), /comments 1 - Inline/);
});
