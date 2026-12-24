# Mustache conformance

The nine JSON files and LICENSE are byte-for-byte copies of the specs/*.json
and root LICENSE from [mustache/spec v1.4.3](https://github.com/mustache/spec/tree/97c05b0652f06ef4cbe12016b8d0e41df31c4b05).
The three files prefixed with ~ cover optional modules. MustacheConformance.cfc
supplies CFML implementations of the ten lambda examples.

The [inventory](../mustache-spec-inventory.json) records the 136 core and 58
optional TestBox names independently of runtime discovery. Each category lists
the full names in upstream order, starting at 1. Review inventory changes
against the upstream release when upgrading. The suites read only the fixtures.

To run one example, copy its full name from the inventory into the TestBox
label filter. For example, with the harness running on its default port, use

```sh
box testbox run bundles=tests.specs.unit.mustache.InheritanceSpec labels="inheritance 20 - Text inside parent"
box testbox run bundles=tests.specs.unit.mustache.InheritanceSpec labels="inheritance 21 - Text inside parent"
```

The first case renders a block override and the second renders default content.
The title doubles as a label because some TestBox versions filter testSpecs by ID.
Failures show JSON-quoted strings to expose tabs and line endings.

The 195 handwritten examples covered these 194 cases and one Stubble regression.
The upstream spelling of “Partial Inheritence” replaces “Partial Inheritance”.
LambdaDelimiterSpec.cfc keeps the section lambda returning only alternate
delimiters outside the upstream suites.
