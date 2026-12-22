import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { compare } from './compare.mjs';

const [baseline, candidate] = process.argv.slice(2);
assert(baseline && candidate, 'Usage: node tables.mjs <baseline directory> <candidate directory>');
const read = path => JSON.parse(readFileSync(path, 'utf8'));
const engines = ['adobe', 'lucee', 'boxlang'];
const reports = engines.map(engine => {
  const base = read(baseline + '/' + engine + '.json');
  const first = read(candidate + '/' + engine + '.json');
  const repeat = read(candidate + '/' + engine + '-repeat.json');
  assert.equal(base.engine, engine);
  for (const report of [first, repeat]) compare(base, report, true);
  return [base, first, repeat];
});

const [base, first] = reports[0];
for (const group of reports) {
  assert.equal(group[0].commit, base.commit);
  assert.equal(group[1].commit, first.commit);
  assert.equal(group[2].commit, first.commit);
}
console.log('# Median measurements\n');
console.log(`Baseline ${base.commit} / candidate ${first.commit} / repeat. Compiled operations show candidate and repeat only.`);
console.log(`Each value is the median of ${base.samples} batch means. Four-worker rows cover one group.`);
for (const [key, unit, scale] of [['medianNs', 'Latency (µs)', 1000], ['medianBytes', 'Allocation (KiB)', 1024]]) {
  for (const compiled of [false, true]) {
    console.log('\n## ' + unit + (compiled ? ' for new operations' : ' for shared cases') + '\n');
    console.log('| Fixture | Mode | Adobe | Lucee | BoxLang |\n|---|---|---:|---:|---:|');
    reports[0][1].results.forEach(({workload, mode}, i) => {
      if (compiled !== ['compile', 'compiled'].includes(mode)) return;
      const cells = reports.map(group => group.slice(compiled ? 1 : 0).map(report => {
        const value = report.results[i][key];
        return value === null ? '—' : (value / scale).toFixed(1);
      }).join(' / '));
      console.log('| ' + [workload, mode, ...cells].join(' | ') + ' |');
    });
  }
}
