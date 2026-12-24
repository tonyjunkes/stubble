import assert from 'node:assert/strict';

export function compare(base, candidate, compiled = false) {
  for (const key of Object.keys(base)) {
    if (!['commit', 'results'].includes(key)) assert.equal(candidate[key], base[key], key);
  }
  for (const report of [base, candidate]) {
    for (const row of report.results) {
      for (const [values, median] of [[row.ns, row.medianNs], [row.bytes, row.medianBytes]]) {
        assert.equal(values.length, base.samples);
        assert(values.every(v => Number.isSafeInteger(v) && v >= 0 || values === row.bytes && v === null));
        assert.equal(median, values.includes(null) ? null : values.toSorted((a,b) => a-b)[Math.floor(values.length/2)]);
      }
    }
  }
  const expected = [...base.results];
  if (compiled) {
    for (const row of base.results.filter(r => r.mode === 'cold')) {
      expected.push({...row, mode: 'compile'}, {...row, mode: 'compiled'});
    }
  }
  assert.equal(candidate.results.length, expected.length, 'Check shared and compiled case counts');
  return expected.map((row, i) => {
    const other = candidate.results[i];
    for (const key of ['mode', 'workload', 'workers', 'sourceChars', 'outputChars']) {
      assert.equal(other[key], row[key], key);
    }
    return [base.results[i], other];
  });
}
