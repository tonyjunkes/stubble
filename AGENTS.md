# AGENTS.md

## Scope

This file applies to the entire repository.

## Project and public contracts

Stubble renders Mustache in standalone CFML and ColdBox. Preserve Mustache
v1.4.3 behavior and portable CFML. Read the [glossary](GLOSSARY.md),
[accepted decisions](docs/adr/) and [migration guide](docs/migration.md)
before changing an observable contract.

Keep all seven CFCs directly under `models/`.

| Component | Responsibility |
| --- | --- |
| Stubble | Public construction, fixed settings, render, compile and cache controls |
| CompiledTemplate | Reusable syntax with fresh data and partials for every render |
| Scanner | Tags, delimiter changes, source positions and standalone lines |
| Compiler | Nesting, paths, diagnostics, inheritance and private compiled nodes |
| Renderer | Execution, local context stack, expansion depth, overrides, lambdas, escaping and output |
| ContextResolver | Dotted lookup, null detection, array positions and CFC access |
| TemplateCache | Per-renderer LRU, concurrent compilation, clear generations and statistics |

Construct with `new models.Stubble()` where mapped or call `.init()` once after
`createObject()`. Application code loads source. Use `render(template, data, partials)`
or `compile(template).render(data, partials)`. Keep syntax immutable and request
state local. Cache only compiled syntax by source and starting delimiters.

`ModuleConfig.cfc` constructs the singleton from final `moduleSettings.stubble`
options (`cacheEnabled`, `cacheMaxEntries`, `maxExpansionDepth`), registers only
`Stubble@stubble` and clears and unmaps it on unload. The global
`renderMustache()` in `helpers/StubbleHelper.cfm` uses that instance.

## Development and validation

- Follow [CONTRIBUTING.md](CONTRIBUTING.md) for setup, focused bundles, full
  verification, coverage, installed consumers and benchmarks. Add a failing
  TestBox BDD example for each behavior change. Use `{{##people}}` in CFML
  strings and `{{#people}}` in template files.
- Put component regressions in `test-harness/tests/specs/unit/`, cross-component
  and concurrency cases in `integration/`, module behavior in `ModuleSpec.cfc`
  and fixtures in `test-harness/tests/resources/`. Leave installed dependencies
  alone. Keep official `unit/mustache/` cases separate from regressions.
- From the root run `box run-script install:dependencies`, start the root
  `server.json` (Lucee 7) and run `box testbox run`. The webroot is `test-harness/` on
  port 8520. Verify full reports for 194 unique upstream cases. Run the Node
  documentation and example checks for standalone and ColdBox changes.
- Shared Java 21 validation requires Adobe 2023/2025, Lucee 6/7/8 and BoxLang 1
  native and CFML compatibility. Stable Adobe and Lucee also run NullSpec with
  FULL_NULL=true. Adobe, Lucee and BoxLang bleeding-edge builds are advisory.
- Native BoxLang coverage exercises standalone unit and integration tests
  against the seven models. HTTP tests cover module wiring. Check output
  before benchmarking and keep performance measurements advisory.
- Keep contributor docs, tests, reports and plans outside the package. Update
  the shipped README and SKILL when consumer behavior changes.

## Documentation & Resources

### Mustache

- Spec: https://github.com/mustache/spec

### CommandBox

- Embedded Server: https://commandbox.ortusbooks.com/embedded-server
- TestBox Integration: https://commandbox.ortusbooks.com/testbox-integration

### TestBox

- Docs: https://testbox.ortusbooks.com/

## Agent skills

### Issue tracker

Track issues and specs in GitHub Issues for `tonyjunkes/stubble`. See `docs/agents/issue-tracker.md`.

### Triage labels

Use the five default triage labels. See `docs/agents/triage-labels.md`.

### Domain docs

Stubble uses a single-context layout with `GLOSSARY.md` and `docs/adr/` at the repository root. See `docs/agents/domain.md`.
