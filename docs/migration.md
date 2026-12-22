# Upgrade Stubble 1.0 to 2.0

Install the 2.x package in place of 1.x under `modules/stubble/`. Restart the application
so cached objects use the new code. Keep a few expected responses from 1.x to compare,
especially empty results, HTML and dates.

## Standalone

Replace `render(template = source, view = person)` with
`render(template = source, data = person)`. Positional calls still take template,
data and partials in that order. Remove `view` from argument collections too.
Passing it even alongside `data` raises `Stubble.ArgumentException` on the renderer,
compiled template or helper.

With the module under your webroot use `new modules.stubble.models.Stubble()`.
The [standalone example](../test-harness/standalone/reuse.cfm) maps `/models`
to Stubble's models directory. Run it to get `Hello Ada!` then `Welcome Grace!`
on separate lines.

```cfml
stubble = new models.Stubble( cacheMaxEntries = 20 );
greeting = stubble.compile( "{{> salutation}} {{name}}!" & chr( 10 ) );
writeOutput( greeting.render( data = { name: "Ada" }, partials = { salutation: "Hello" } ) );
writeOutput( greeting.render( data = { name: "Grace" }, partials = { salutation: "Welcome" } ) );
```

If using `createObject("component", "models.Stubble")`, append `.init()` once.
Move `configureCache()` options into construction. Defaults are `cacheEnabled = true`,
`cacheMaxEntries = 200` and `maxExpansionDepth = 64`. Use a boolean and two positive
whole numbers. Strings, fractions for limits and reinitializing the renderer raise
`Stubble.ConfigurationException`. Construct another renderer for different settings.

Replace `tokenize()` and `parse()` with `compile(source)` for validation or reuse.
Remove tokenizer, parser and `ITemplateCache` injection. There is no supported
token or tree inspection API. For custom starting delimiters prefix the source
with a delimiter tag such as `{{=<% %>=}}`. Load files yourself and compile new
source when it changes. You can share the compiled template across requests,
even with caching disabled or after clearing the cache.

## ColdBox

Merge this override into `moduleSettings` in your application's `configure()`.
All three constructor settings are available here. ColdBox validates them at
startup. Reload the module to replace the singleton and its cache.

```cfml
moduleSettings = { stubble : { cacheMaxEntries : 7 } };
```

Replace individual model aliases such as `Parser@stubble` with
`property name="stubble" inject="Stubble@stubble";` in the handler.
This is the only supported mapping. Call `variables.stubble.compile(source)`
for reuse. For a single greeting use the [handler](../test-harness/handlers/Examples.cfc)
and [view](../test-harness/views/example.cfm) below.

```cfml
prc.person = { name: "Ada & Co" };
prc.greeting = variables.stubble.render( template = "Handler: {{name}}", data = prc.person );
```

```cfml
message = prc.greeting & chr( 10 ) & renderMustache( template = "View: {{name}}", data = prc.person ) & chr( 10 );
```

The global helper uses the same instance. Change its named `view=` to `data=`
too. Keep ColdBox's own `event.setView(view = ...)` intact.
[Run both examples](../README.md#examples) and check for `Handler: Ada &amp; Co`
and `View: Ada &amp; Co` on consecutive lines.

## Audit templates and data

Mustache defines matching sections, escaping by default, dotted lookup and
standalone whitespace. Stubble runs the [v1.4.3 corpus](https://github.com/mustache/spec/tree/v1.4.3/specs),
including optional lambdas, inheritance and dynamic names. The CFML type
conversions, object access, array positions and expansion limit below are
Stubble policies.

- Close `{{#items}}` with `{{/items}}`. Replace `{{/#items}}` and match case
  exactly, including block names. Double the opening hash inside CFML strings
  (`{{##items}}`). In template files keep one hash.
- Pass typed flags. Missing, null, false, numeric zero, empty strings, empty arrays
  and empty queries select `{{^items}}`. Empty structs and every nonempty string
  (including whitespace, `"0"`, `"false"` and `"no"`) select the ordinary section.
- Use `{{.}}` for the current context. Only the first segment of `{{user.name}}`
  searches outward. A retained null masks outer data and prints nothing. If the
  engine drops the key, lookup continues outward. Test both null modes where available.
- Use `{{items.1.name}}` for the first array item. Zero, signs, leading zeros,
  exponents and out-of-range indexes are missing. A dot starts another segment.
  Empty segments are syntax errors. Struct keys keep their native rules.
- Replace direct query output with `{{#people}}{{name}}{{/people}}{{^people}}None{{/people}}`.
  Rows become contexts in order, preserving the cursor and contents. Missing columns
  can fall back to surrounding data. Supply counts and row numbers yourself.
  See the [query and inheritance example](standalone.md#render-a-query-with-a-shared-page).
- Serialize collections explicitly if you need text. Arrays, structs, queries and
  unsupported objects print nothing even in raw tags. Booleans print `true` or
  `false`, numbers print numeric text and Java UUIDs use standard hyphenated text.
- Ordinary interpolation replaces `& < > " ' /` with
  `&amp; &lt; &gt; &quot; &#x27; &#x2f;` respectively. Use `{{{html}}}` or
  `{{&html}}` only for trusted raw content.
- Format localized dates before rendering. Timestamps use whole seconds and the
  active ISO offset (`2024-12-03T09:05:36-05:00`, or `Z` for UTC). Distinct date
  and time types keep only their respective parts. Date-like strings stay literal.
- Expose a public data field or a public getter with zero declared arguments.
  For `{{active}}`, lookup tries the field, then `getActive()`, then `isActive()`,
  including inherited and generated accessors. Replace arbitrary CFC methods
  and reflective Java bean or field access with prepared data or explicit closures.

## Replace callbacks and diagnose failures

[Run the lambda example](standalone.md#return-template-source-from-lambdas).
Capture needed application values in a closure. Drop the injected context and
render callback. Interpolation invokes `function() { return "Hello {{name}}!"; }`
and renders its result with default delimiters before applying the tag's escaping.
A section invokes `function(body) { return "[" & arguments.body & "]"; }` with
the raw body and uses the section's opening delimiters. Both run per occurrence
in the current context. Inverted sections skip functions without invoking them.

Pass partials and parents by name as source strings or zero-argument providers.
A provider runs on each inclusion even when syntax is cached. A dynamic selector
such as `{{>*card}}` resolves once per inclusion, using interpolation lambda rules
for a callable. Missing selectors or templates insert nothing. Keep names consistent
with native struct case rules.

| Failure | What to check |
| --- | --- |
| `Stubble.SyntaxException` | Check the one-based line and column and matching opener. Compilation checks even skipped root sections. Included or returned source is checked only when reached. |
| `Stubble.PartialException` | Find the named partial or parent and ensure its value or provider result is a string. |
| `Stubble.ExpansionDepthException` | Check the reported source and tag for recursion. Root depth is zero. Active partials, parents and both lambda kinds share the limit of 64 by default. Siblings reuse depth and ordinary sections and rows cost none. The next provider or lambda is rejected before invocation. |

Application exceptions from getters, providers and lambdas propagate. Test a
missing value, an empty list and a populated list, then render twice with
different partials to catch accidental dependencies on the first request.

## Moving between Stubble and bx-mustache 2.0

Use Stubble's renderer methods in place of the BoxLang module functions
`mustacheRender()` and `mustacheCompile()`. ColdBox adds only `renderMustache()`.
Stubble accepts queries directly as row sections. For a shared template with
bx-mustache, supply an array of row structs instead. Catch Stubble's
`Stubble.*` exceptions in place of `Mustache.*`.
