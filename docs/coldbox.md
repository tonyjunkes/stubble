# ColdBox

[Start the example server](../README.md#examples), then [run the handler and view](http://127.0.0.1:8637/index.cfm?event=examples.index).

In a ColdBox application, install Stubble under `modules/stubble/` and reload
the application so ColdBox discovers the module. The harness loads the checkout
as a module. Neither approach needs the standalone application's `/models` mapping.

1. The [Examples handler](../test-harness/handlers/Examples.cfc) injects
   `Stubble@stubble` and calls `variables.stubble.render()`. It puts the result
   and the original data in the private request collection (`prc`).
2. The [view](../test-harness/views/example.cfm) calls `renderMustache()` with
   the same data. The module provides this helper to ColdBox views. Both calls
   accept `template`, optional `data` and optional `partials` in that order.

The example sends plain UTF-8 text without a layout so you can see both escaped
values and compare the lines directly.

```text
Handler: Ada &amp; Co
View: Ada &amp; Co
```
