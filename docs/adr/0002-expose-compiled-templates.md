# Expose compiled templates and keep parsing private

Stubble 1.0 lets callers inspect tokens and syntax trees or inject a tokenizer, parser or cache, which ties application code to how the engine represents a template. Stubble 2.0 exposes validation and reuse through an immutable, thread-safe compiled template with fresh data and partials on each render. Tools that relied on the old syntax tree lose direct access, but the engine can now change its representation without changing the rendering API.
