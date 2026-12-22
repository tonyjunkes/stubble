import test from 'node:test';
import assert from 'node:assert/strict';
import { compare } from './compare.mjs';

const baseline = {
  version: 'example', heapBytes: 1024, cacheEntries: 200, iterations: 10, samples: 3,
  results: ['cold', 'warm'].map(mode => ({
    workload: 'small', mode, workers: 1, sourceChars: 15, outputChars: 14,
    ns: [30, 10, 20], medianNs: 20, bytes: [null, null, null], medianBytes: null,
  })),
};

test('matching settings allow a paired comparison, changed settings disqualify it', () => {
  assert.equal(compare(baseline, baseline).length, baseline.results.length);
  for (const key of ['heapBytes', 'cacheEntries', 'iterations', 'version']) {
    assert.throws(() => compare(baseline, {...baseline, [key]: 0}), new RegExp(key));
  }
});

test('rejects a different workload, truncated samples or a stale median', () => {
  for (const patch of [{workers: 4}, {outputChars: 1}, {ns: [1]}, {medianNs: 0}]) {
    const candidate = structuredClone(baseline);
    Object.assign(candidate.results[0], patch);
    assert.throws(() => compare(baseline, candidate));
  }
});

test('compiled cases must cover each serial fixture in both modes', () => {
  assert.throws(() => compare(baseline, baseline, true), /compiled/);
});
