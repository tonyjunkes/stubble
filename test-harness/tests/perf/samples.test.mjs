import { test } from 'node:test';
import assert from 'node:assert/strict';
import { summarize } from './samples.mjs';

test('a case-only difference in any caller disqualifies the sample', () => {
  assert.throws(() => summarize([[1, 5, 100, 'Ada'], [2, 7, 200, 'ada']], ['Ada', 'Ada']), /mismatch/);
});

test('concurrent latency spans first start to last end and allocations sum across callers', () => {
  assert.deepEqual(summarize([[2, 7, 100, 'A'], [1, 4, 200, 'B']], ['A', 'B']), [6, 300]);
});

test('an invalid timing cannot become a published measurement', () => {
  assert.throws(() => summarize([[8, 7, 100, 'A']], ['A']), /timing/);
});
