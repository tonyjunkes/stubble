# Contributing to Stubble

Start with the [glossary](GLOSSARY.md), [architecture decisions](docs/adr/)
and [component map](AGENTS.md). For changes affecting callers, check the
[migration guide](docs/migration.md) and update the examples alongside the code.

## Run a change locally

Use Java 21, CommandBox and Node.js 22+ from the checkout root. Install the
harness dependencies (including TestBox 7.3.0), then start one server.

```sh
box run-script install:dependencies
box server start --noSaveSettings
box testbox run bundles=tests.specs.ModuleSpec
```

The [runner](http://127.0.0.1:8520/tests/runner.cfm) lives under the
`test-harness/` webroot. Use a dotted bundle path relative to that directory.
Start with one failing BDD example, make it pass, then run the full suite.

| Change | Where to add or select a test |
| --- | --- |
| CFML values or name lookup | `tests.specs.unit.ValueSpec`, `QuerySpec`, `NullSpec` or `CfcLookupSpec` |
| Syntax or nested output | `tests.specs.unit.CompilerSpec`, `InclusionSpec` or `BlockInheritanceSpec` |
| Compilation, expansion limits or concurrent reuse | [integration suites](test-harness/tests/specs/integration/) |
| ColdBox settings, reload or helper | [ModuleSpec](test-harness/tests/specs/ModuleSpec.cfc) |
| Upstream Mustache behavior | [fixture suites](test-harness/tests/specs/unit/mustache/) |

Keep the [v1.4.3 fixtures](test-harness/tests/resources/mustache-spec/) unchanged.
Put additional regressions outside the upstream suites. Compare exact text,
including indentation, line endings and case. Exercise immediate and compiled
rendering when both paths are affected.

## Verify before submitting

With the same server running, run these commands in Bash. The CLI uses the
runner in [box.json](box.json). The Node examples default to the separate
README example port, so set the origin explicitly here.

```bash
STUBBLE_URL=http://127.0.0.1:8520 node --test test-harness/docs.test.mjs test-harness/examples.test.mjs
node --test tools/validation/verify-http.test.mjs
box testbox run outputFile=http-results.json
node tools/validation/verify-http.mjs http-results.json lucee@7
box server stop name=stubble
```

Check both the TestBox exit status and the verifier. Only use a fresh full
report for verification. The verifier requires 136 core and 58 optional
cases exactly once by category and ordinal, including two identically titled
inheritance cases. Delete the local JSON report after inspection.

[Shared validation](.github/workflows/validate.yml) runs Adobe 2023 and 2025,
Lucee 6, 7 and 8, and BoxLang 1 in CFML compatibility and native modes.
The shared [server.json](server.json) defaults to Lucee 7. Stop the current
server before reusing port 8520. To try another Lucee version locally, use
`box server start serverConfigFile=server.json name=stubble-lucee6 cfengine=lucee@6 --noSaveSettings`
and stop it by that name. CommandBox manages separate server homes.
CI sets the engine and Adobe or BoxLang installation hooks in each job's
checkout. The three Adobe, Lucee and BoxLang `@be` jobs are advisory.
For BoxLang servers install the CommandBox integration with
`box install commandbox-boxlang`. Older CFConfig versions may need
`BOX_CONFIG_MODULESEXCLUDE='["commandbox-cfconfig"]'` prefixed to the Lucee 8
startup command if no `luceeServer@8` provider is available.

Stable Adobe and Lucee also require a focused run after restarting with full
null support. BoxLang already supports nulls. For example, in Bash run

```bash
FULL_NULL=true box server start --noSaveSettings
box testbox run bundles=tests.specs.unit.NullSpec
box server stop name=stubble
```

## Coverage, packaging and performance

Use the native BoxLang 1.20.0 CLI with Java 21 and the installed dependencies.
No server is needed.

```sh
boxlang --bx-config ./test-harness/coverage/profile.json ./test-harness/coverage/Run.bx
```

This replaces `.artifacts/coverage/`. Inspect `summary.md`, `html/index.html`,
`lcov.info` and `cobertura.xml` there or download CI's `model-coverage` artifact.
Only the seven model CFCs and standalone unit and integration suites count.
Check discovery and nonempty capture for every model. There is no percentage gate.
Run `python test-harness/coverage/test_command.py` for intentional failure cases
when changing coverage tooling.

For distribution changes, run the [installed consumer checks](tools/validation/verify-package.test.mjs)
with `node --test tools/validation/verify-package.test.mjs`. They install a Git
archive of `HEAD` into two temporary applications outside the harness, so
checkout mappings cannot hide missing files or broken module discovery.
Stop the example server first to free ports 8636 and 8637. Keep the
package allowlist limited to models, helpers, ModuleConfig.cfc, box.json,
LICENSE, README.md and SKILL.md.

For performance work follow the [benchmark protocol](test-harness/tests/perf/README.md)
in an isolated webroot. Record runtime, revision, JVM, hardware, cache settings,
workers and sample sizes. Verify identical output before timing. Separate cold
compilation from warm rendering and report medians and allocations where available.
Treat measurements as advisory.
