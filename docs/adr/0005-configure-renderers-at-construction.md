# Configure each renderer once at construction

Stubble 1.0 lets callers change cache settings while other requests use the same ColdBox singleton. In 2.0 each renderer owns a cache and fixed settings so all its callers, including compiled templates, share predictable behavior. Applications that need different settings construct a separate renderer.

ColdBox registers only `Stubble@stubble` with WireBox and constructs it from the application's final module settings. The `renderMustache()` helper uses that same instance. Explicit registration keeps the supported injection contract independent of file layout and allows a module reload to pick up new settings.
