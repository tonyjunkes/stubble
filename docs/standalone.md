# Standalone CFML

[Start the example server](../README.md#examples) before opening the links below.
Each page is a complete CFML script. Follow its source link to adapt it.

## Render a greeting

[Run the greeting](http://127.0.0.1:8637/standalone/index.cfm) · [Source](../test-harness/standalone/index.cfm)

When CommandBox installs the package in a web-accessible `modules/stubble/`,
use `new modules.stubble.models.Stubble()`. The checkout has no such installation.
Its [Application.cfc](../test-harness/standalone/Application.cfc) maps `/models`
to the repository's models directory, so the scripts use `new models.Stubble()`.

The greeting prints `Hello Ada &amp; Co!` as plain text so you can see the HTML
escaping from `{{name}}`. Use `{{{name}}}` only for trusted markup.

## Reuse a compiled template

[Run two greetings](http://127.0.0.1:8637/standalone/reuse.cfm) · [Source](../test-harness/standalone/reuse.cfm)

Compile once and pass each person's data and salutation partial to the compiled
template's `render(data, partials)`. The first call prints `Hello Ada!` and the
second prints `Welcome Grace!`. Neither input is fixed at compile time.

## Render a query with a shared page

[Run the report](http://127.0.0.1:8637/standalone/report.cfm) · [Source](../test-harness/standalone/report.cfm)

The application reads three UTF-8 files relative to the script. It passes the
[report](../test-harness/standalone/report.mustache) as the template and the
[page](../test-harness/standalone/page.mustache) and [row](../test-harness/standalone/row.mustache)
as strings in the partials struct. Stubble resolves names from that struct.

The child inherits `{{<page}}` and overrides its `{{$heading}}` block. In the
parent, `{{#people}}` visits the query rows in order. Each `{{> row}}` sees the
current row's name and supplies its own line feed.

```text
Contributors
- Ada &amp; Co
- Grace
```

## Return template source from lambdas

[Run both lambdas](http://127.0.0.1:8637/standalone/lambdas.cfm) · [Source](../test-harness/standalone/lambdas.cfm)

The interpolation lambda receives no arguments and returns `Hello {{name}}!`.
The section lambda receives the raw body `Hello {{name}}` and wraps it in
brackets. Stubble renders the returned source against the same data, producing
`Hello Ada!` and `[Hello Ada]` on separate lines.

Write `{{#wrap}}` in a Mustache file. In a CFML string, write `"{{##wrap}}"`
so CFML passes one literal hash to Stubble. The closing tag is always `{{/wrap}}`.
