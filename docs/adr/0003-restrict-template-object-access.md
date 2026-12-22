# Restrict object access during template lookup

Stubble 1.0 can return a public component method as a function value, which the renderer can then invoke as a lambda. Stubble 2.0 limits object lookup to public data properties and recognized zero-argument accessors, while allowing applications to supply lambdas explicitly. A template can read a customer's name without gaining the ability to call an unrelated method such as `save()`.

The Mustache [interpolation](https://github.com/mustache/spec/blob/v1.4.3/specs/interpolation.yml) and [section](https://github.com/mustache/spec/blob/v1.4.3/specs/sections.yml) rules describe both key lookup and same-name method calls. Stubble treats a CFC as a set of exposed data fields for lookup. Applications that need other behavior can pass a callable explicitly.
