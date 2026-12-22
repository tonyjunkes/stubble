export function summarize(rows, expected) {
  if (rows.length !== expected.length || rows.some((row, i) => row[3] !== expected[i])) {
    throw Error('Render output mismatch');
  }
  if (rows.some(([start, end]) => !Number.isFinite(start) || !Number.isFinite(end) || end <= start)) {
    throw Error('Invalid timing');
  }
  const duration = Math.max(...rows.map(r => r[1])) - Math.min(...rows.map(r => r[0]));
  const bytes = rows.some(r => r[2] < 0) ? null : rows.reduce((sum, r) => sum + r[2], 0);
  return [duration, bytes];
}
