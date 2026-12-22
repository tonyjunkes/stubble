# Standalone render benchmark

Compare two revisions on the same machine. Keep generated reports under
`.artifacts/` because they contain host details, JVM settings and local timings.
Timing has no CI threshold.

## Repeat a run

Use Git, Node 22+ and CommandBox with Java 21. Start in the
repository root. Use a **fresh, dedicated localhost webroot** for each run.
The driver writes a temporary endpoint that accepts templates and uses a
server-scoped renderer. Never deploy it or share the server with another app.
No harness dependencies are needed.

| Driver name | CommandBox cfengine | Port | Observed runtime |
| --- | --- | --- | --- |
| adobe | adobe@2025.0.15+332116 | 8614 | 2025,0,15,332116 |
| lucee | lucee@8.0.0+310 | 8615 | 8.0.0.310 |
| boxlang | boxlang@1.18.6+62 | 8616 | 1.18.0+66 |

The BoxLang servlet package reports a different core version. The driver
uses a native `.bxm` entry point without installing a compatibility module.
If an older CFConfig module lacks a Lucee 8 provider, use a separate
PowerShell process and set
`$env:BOX_CONFIG_MODULESEXCLUDE='["commandbox-cfconfig"]'` before startup.

Run this PowerShell 7 example for each engine, first with `1.0.0` as the
baseline, then with `HEAD` as the candidate. Adjust the package and port to
match the engine. Run only one driver at a time.

```powershell
$engine = 'adobe'
$package = 'adobe@2025.0.15+332116'
$port = 8614
$revision = '1.0.0'
$group = if ($revision -eq '1.0.0') { 'baseline' } else { 'candidate' }
$out = New-Item -ItemType Directory ".artifacts/perf/$group" -Force
$name = 'stubble-perf-' + [guid]::NewGuid().ToString('N')
$root = (New-Item -ItemType Directory ".tmp/$name" -Force).FullName
git archive $revision models -o "$root.zip"
Expand-Archive "$root.zip" $root
Push-Location $root
try {
    box server start name=$name cfengine=$package port=$port openbrowser=false javaVersion=openjdk21_jre heapSize=768
    if ($LASTEXITCODE) { throw 'Server failed to start' }
} finally { Pop-Location }
try {
    $driver = 'test-harness/tests/perf/run.mjs'
    if ($group -eq 'baseline') {
        node $driver $engine $port $root $revision > "$out/$engine.json"
        if ($LASTEXITCODE) { throw 'Discard failed run' }
    } else {
        foreach ($suffix in '', '-repeat') {
            node $driver $engine $port $root $revision --compiled > "$out/$engine$suffix.json"
            if ($LASTEXITCODE) { throw 'Discard failed run' }
        }
    }
} finally { box server stop name=$name }
```

The driver checks the extracted files against Git before writing its endpoint.
Keep the server on that exact webroot and revision throughout the run.
The candidate runs also time explicit compilation and compiled reuse.
After collecting all three engines, validate the settings and samples and
generate the comparison locally.

```sh
node --test test-harness/tests/perf/*.test.mjs
node test-harness/tests/perf/tables.mjs .artifacts/perf/baseline .artifacts/perf/candidate > .artifacts/perf/tables.md
```

## Reading a sample

[run.mjs](run.mjs) defines the inputs and independent expected strings.
Each condition gets a new initialized renderer with a 200-entry limit.
One full validation batch precedes two warmup batches and seven measured
batches. Each batch contains ten iterations. Every caller's returned string
must match exactly, including case and whitespace, or the driver aborts
without printing a report. Source and output lengths are in characters for
the main template and rendered result. Names vary from Person0 to Person9
in serial runs. The large fixture has a 64 KiB ASCII prefix and the dense
fixture contains 128 adjacent tags.

- Cold clears the cache before each render, so parsing is timed. Warm reuses
  the primed source. Disabled uses the same data sequence with caching off.
- Concurrent iterations send four HTTP requests with distinct names to one
  renderer. A cyclic barrier releases the callers together. Identical cold
  clears once before each group. Unrelated warm uses four distinct prefixed
  templates primed during validation. Scheduling can still stagger execution.
- Each `ns` value is the rounded mean of ten server-side intervals measured
  with `System.nanoTime()`. Serial intervals surround one render. Concurrent
  intervals span the earliest start through the latest finish for the whole
  group. Startup, HTTP transport, fixture setup, cache clearing, barrier
  wait and output checks are outside the intervals.
- `bytes` uses the JVM Threading MBean's CurrentThreadAllocatedBytes delta
  summed over callers per iteration and averaged over the batch. It includes
  counter and clock overhead. Adobe blocked reflective access to the JMX
  implementation on Java 21, recorded as null. Each median is the middle of
  seven sample means. Compare matching conditions on the same runtime and
  consider sample spread, JIT and GC effects before drawing conclusions.
