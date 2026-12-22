---
name: stubble
description: Render Mustache templates in standalone CFML or ColdBox applications with Stubble.
---

Run `box install stubble` from the application root. For a standalone app with
`modules/stubble` under its webroot, reuse the renderer and compile repeated templates.

```cfml
renderer = new modules.stubble.models.Stubble();
greeting = renderer.compile("Hello {{name}}!");
first = greeting.render({ name: "Ada" });
second = greeting.render({ name: "Grace" });
```

In ColdBox, let the framework discover the module. Inject the singleton with
`property name="stubble" inject="Stubble@stubble";` and call
`variables.stubble.render(template, data, partials)`. In views use
`renderMustache("Hello {{name}}!", { name: "Ada" })`.

Use double braces for HTML escaping. Pass partials as a struct of template
strings or zero-argument providers returning strings. Query sections iterate
rows. CFC lookup checks public fields, then public zero-argument `getX()` and
`isX()` accessors. Supply closures explicitly for lambdas. Other methods are
inaccessible. Escape section markers as `{{##items}}` inside CFML string literals.

Check `Stubble.SyntaxException` for malformed templates and
`Stubble.PartialException` for invalid partial values. Active partials, parents
and lambdas share `maxExpansionDepth` (default 64). Exceeding it raises
`Stubble.ExpansionDepthException`.
