# Stubble

Stubble renders Mustache templates in standalone CFML and ColdBox. Use
`render()` for one request or `compile()` to reuse the same template with
fresh data and partials. Each renderer owns a bounded, thread-safe cache.

Upgrading from 1.0? Follow the [migration guide](docs/migration.md).
See [Contributing](CONTRIBUTING.md) for local checks and design decisions.
These links refer to the source checkout. Installed packages omit the guides.

## Requirements

- Adobe ColdFusion 2023+
- Lucee 6+
- BoxLang 1+ (both CFML compat module and native)

> Older CFML engines may still work, providing they support the functionality leveraged, but this project targets supported runtimes.

## Supported Mustache Features

For a high-level overview of the syntax itself, see the [Mustache manual](https://mustache.github.io/mustache.5.html).

Stubble tests the core and optional [Mustache v1.4.3 cases](https://github.com/mustache/spec/tree/v1.4.3/specs), including these features.

- Variables (escaped and unescaped)
- Sections and inverted sections
- Dotted names
- Implicit iterator
- Partials
- Comments
- Alternate delimiters
- Lambdas
- Inheritance with blocks and parents


## Installation

Run this command from the application root. ColdBox discovers the module in `modules/stubble/` automatically. For standalone use, the examples assume that directory is under the webroot.

```bash
box install stubble
```

## Usage

Both `stubble.render(template, data = {}, partials = {})` and the ColdBox helper `renderMustache(template, data = {}, partials = {})` accept named or positional arguments. Omitted data and partials each default to an empty struct.

When upgrading to 2.0, replace named `view=` arguments with `data=`. Passing `view=` raises `Stubble.ArgumentException` even if you also pass `data=`. Positional calls keep the same order.

### Standalone

With the package installed under the webroot, render a greeting like this.

```cfml
<cfscript>
stubble = new modules.stubble.models.Stubble();
writeOutput( stubble.render( "Hello {{name}}!", { name: "Ada & Co" } ) );
</cfscript>
```

The result is `Hello Ada &amp; Co!`. The [standalone examples](docs/standalone.md)
use `new models.Stubble()` because their application maps `/models` to the checkout.
That shortcut requires your own mapping.

### ColdBox

Inject `property name="stubble" inject="Stubble@stubble";` in a handler and call
`variables.stubble.render(template, data)`. In a view, use `renderMustache(template, data)`.
See the [ColdBox example](docs/coldbox.md) or [run both applications](#examples).

### Variables

Data:

```javascript
{
  name: "Stubble",
  version: "2.0.0"
}
```

Template:

```mustache
{{name}} v{{version}}
```

Output:

```
Stubble v2.0.0
```

#### Dotted Names

`{{.}}` selects the current context. For `{{user.name}}`, Stubble searches
outward for `user`, then looks up `name` only on that user. A retained null
shadows outer values and renders as blank. If the runtime discards the key
entirely during assignment or JSON deserialization, it behaves like any other
missing key and the search continues outward.

Array positions start at one. Use `{{engines.2.name}}` for the second engine.
Zero, leading zeros, signs, exponents and out-of-range positions are missing.
A dot separates path segments, so `1.5` is two lookups. Structs keep their
native key and case rules, including literal keys such as `01` and `+1`.

Data:

```javascript
{
  engines: [
    { name: "ColdFusion", org: "Adobe" },
    { name: "Lucee", org: "Lucee Association" },
    { name: "BoxLang", org: "Ortus Solutions" }
  ]
}
```

Template:

```mustache
{{#engines}}
{{name}} by {{org}}
{{/engines}}
```

Output:

```
ColdFusion by Adobe
Lucee by Lucee Association
BoxLang by Ortus Solutions
```

### Rendering values

Ordinary tags escape `&`, `<`, `>`, `"`, `'` and `/` as `&amp;`, `&lt;`, `&gt;`,
`&quot;`, `&#x27;` and `&#x2f;`. Both `{{{value}}}` and `{{&value}}` skip escaping.
All three forms preserve strings, render numbers as numeric text and use lowercase
`true` and `false`. Missing values, nulls, arrays, structs, queries and unsupported
objects insert empty text. Java UUIDs use their standard hyphenated form.

Timestamps use the active offset and whole seconds, such as
`2024-12-03T09:05:36-05:00` or `2024-12-03T14:05:36Z`. Date-like strings stay
strings. Some engines return a full timestamp from `createDate()` or `createTime()`.
Stubble preserves distinct date-only and time-only values when the runtime exposes
them. Use Java `LocalDate` or `LocalTime` for portable `2024-12-03` or `09:05:36` output.

### Queries and components

A section such as `{{#people}}{{name}}{{/people}}` visits each query row in
order. Use column names inside the section. Rendering leaves the query
cursor unchanged. A null array item keeps its position and prints as blank.

For a CFC, `{{name}}` reads a public field first, then tries public `getName()`
and `isName()` accessors with zero declared arguments. Generated and inherited
getters work too. A null getter prints nothing and masks outer values.
Templates cannot call arbitrary methods. Supply closures explicitly for lambdas.

### Sections

Missing values, null, boolean false, numeric zero, empty strings, empty arrays
and empty queries are falsey. Empty structs and every nonempty string are truthy, including whitespace,
`"no"`, `"false"` and `"0"`.

> A note on sections in CFML:
> - Native Mustache syntax in `.mustache` files works as expected.
> - Inside `.cfc` and `.cfm` string literals, a literal `#` must be escaped as `##`, so native Mustache section syntax appears in source as `{{##people}}`.

Data:

```javascript
{
  engines: [
    { name: "ColdFusion" },
    { name: "Lucee" },
    { name: "BoxLang" }
  ]
}
```

Template:

```mustache
{{#engines}}
{{name}}
{{/engines}}
```

Output:

```
ColdFusion
Lucee
BoxLang
```

#### Implicit Iterator

Data:

```javascript
{
  engines: [
    "ColdFusion",
    "Lucee",
    "BoxLang"
  ]
}
```

Template:

```mustache
{{#engines}}
{{.}}
{{/engines}}
```

Output:

```
ColdFusion
Lucee
BoxLang
```

### Lambdas

Stubble calls an interpolation lambda with no arguments. It renders the returned
source in the current context using `{{ }}`, even inside alternate delimiters.
Ordinary interpolation escapes the rendered result. Triple braces and `{{&name}}`
insert it directly.

A section lambda receives one argument, the exact text between the opening and
closing tags. Its result renders in the current context using the delimiters
that opened the section. Each occurrence calls the function again, including
when you reuse a compiled template. Inverted sections skip functions entirely.

When migrating from 1.x, capture application values in a closure or return tags
that look them up. Replace calls to the injected render callback with returned
template source. For example, this section wraps the body before Stubble renders it.

```cfml
stubble.render("{{##wrap}}Hello {{name}}{{/wrap}}", {
  name: "Ada",
  wrap: function(body) { return "[" & arguments.body & "]"; }
}); // [Hello Ada]
```

#### Function Expression

Data:

```javascript
{
  greeting: "Hello",
  name: function() {
    return "World";
  }
}
```

Template:

```mustache
{{greeting}} {{name}}
```

Output:

```
Hello World
```

#### Arrow Function Expression

Data:

```javascript
{
  calc: () => { return 2 * 4; }
}
```

Template:

```mustache
2 * 4 = {{calc}}
```

Output:

```
2 * 4 = 8
```

### Advanced Mustache Features

#### Alternate Delimiters

```mustache
{{=<% %>=}}(<%text%>)
```

#### Dynamic Partials

```mustache
{{>*currentPartial}}
```

Resolve `currentPartial` from the current context and render the matching partial from the `partials` struct.

#### Inheritance

```mustache
{{<layout}}
  {{$body}}Hello {{name}}{{/body}}
{{/layout}}
```

Use parent templates with block overrides to compose layouts while keeping rendering inside the current context.

## Examples

From a fresh source checkout, run these commands in the repository root with
CommandBox, Java 21 and Node.js 22+. The server uses `test-harness/` as its
webroot. The port override keeps this run separate from the usual test server.

```sh
box run-script install:dependencies
box server start serverConfigFile=server.json name=stubble-examples port=8637 --noSaveSettings
node --test test-harness/examples.test.mjs
```

Open the [standalone greeting](http://127.0.0.1:8637/standalone/index.cfm)
or the [ColdBox handler and view](http://127.0.0.1:8637/index.cfm?event=examples.index).
The [standalone guide](docs/standalone.md) also links to compiled reuse, query
rows, file partials, inheritance and lambdas. The checks compare every response
byte, including escaping and final line feeds. CI sets `STUBBLE_URL` to the
harness origin on port 8520. The production package excludes the examples.

Stop the example server with `box server stop name=stubble-examples`.

## Renderer settings

Use `new modules.stubble.models.Stubble()` for the defaults shown below. Each renderer owns its cache and keeps its settings for its lifetime. When creating the component manually with `createObject("component", "modules.stubble.models.Stubble")`, call `.init()` once with the same options.

```cfml
renderer = new modules.stubble.models.Stubble(
    cacheEnabled = true,
    cacheMaxEntries = 200,
    maxExpansionDepth = 64
);
```

In ColdBox, set these options in `moduleSettings.stubble` before startup. The module constructs one renderer for injection and the global helper. Supply a boolean for `cacheEnabled` and positive whole numbers for both limits. Invalid settings raise `Stubble.ConfigurationException`.

Root rendering starts at depth zero. Active partials, parents and lambdas
share `maxExpansionDepth` (64 by default). Siblings reuse depth. Ordinary
sections and rows cost none. Stubble raises `Stubble.ExpansionDepthException`
before invoking a provider or lambda beyond the limit.

Malformed templates raise `Stubble.SyntaxException` with a source location.
Partials and parents accept source strings or zero-argument providers returning
strings. Invalid values raise `Stubble.PartialException`.

## Public API

- `render( required string template, any data = {}, struct partials = {} )`
  Renders a template string against the supplied data and partial map.
- `compile( required string template )` validates the root source and returns a
  reusable compiled template. Its `render( any data = {}, struct partials = {} )`
  checks included source when reached. Pass strings or zero-argument functions
  returning strings as partials.
- `clearCache()` removes compiled entries and resets statistics. Existing
  compiled templates remain usable.
- `getCacheStats()` returns a snapshot with `enabled`, `maxEntries`,
  `currentEntries`, `hits`, `misses` and `evictions`.

## Acknowledgments

Stubble was heavily based and inspired by the [vast Mustache ecosystem](https://mustache.github.io/) and the many developers who have made it all possible. Thanks!
