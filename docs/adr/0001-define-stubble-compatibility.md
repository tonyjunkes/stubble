# Define Stubble 2.0 compatibility around Mustache and portable CFML

Stubble 1.0 exposes parser structures and cache controls, so changing the engine can also change application code. For 2.0 we keep the Stubble package and module identity, standalone CFML and ColdBox usage, and the full Mustache v1.4.3 specification including dynamic names, inheritance and lambdas. We allow breaking API changes with migration guidance so one framework-independent engine can serve both entry points without carrying forward every 1.0 implementation contract.

Use bx-mustache as a source of behavioral examples and regressions. Where the specification leaves room for interpretation, Stubble can choose behavior that better serves CFML applications and document the difference.
