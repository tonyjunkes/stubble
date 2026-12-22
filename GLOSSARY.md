# Stubble

Stubble combines Mustache templates with application data to produce text. The standalone engine and ColdBox module share this vocabulary.

## Language

**Template**

Text that can contain literal content and Mustache **tags**.

**Tag**

A Mustache instruction enclosed by the active delimiters, such as `{{name}}`.

**Standalone tag**

A **tag** whose surrounding spaces, tabs and line ending are removed when it appears alone on a line. Comments and **partial** inclusions qualify. An **interpolation** keeps the surrounding whitespace.

**Renderer**

The part of Stubble that combines a **template**, **template data** and any **partials** to produce text.

**Template data**

The values supplied to a **renderer** as the initial **context** for a **template**.
_Avoid_ `view`, which can also mean the page a ColdBox application displays.

**Compiled template**

A reusable **template** whose syntax has been checked. Each rendering takes its own data and **partials**.

**Context**

A value available for name lookup while rendering a **template**. Inside a list, each item becomes the current **context** in turn.

**Context stack**

The ordered **contexts** available at a particular **tag**, from the current value outward to the original **template data**.

**Dotted name**

A path such as `user.name` or `users.2.name` that identifies a value within nested data. Only the first part searches the **context stack**.

**Interpolation**

The insertion of a value into the output at a **tag** such as `{{name}}`. Ordinary interpolation escapes HTML, while `{{{name}}}` and `{{& name}}` insert raw text.

**Section**

A region between matching **tags** whose value determines whether and how often its contents appear.

**Inverted section**

A **section** such as `{{^guests}}No guests{{/guests}}` that appears once when the corresponding ordinary **section** would have no items.

**Falsey value**

A value for which an ordinary **section** has no items. Missing names, null, false, numeric zero, empty strings, empty arrays and empty queries are falsey.

**Query section**

A **section** whose value is a query. Each row becomes the current **context** in turn, with column names available for lookup.

**Lambda**

A callable value supplied as data for an **interpolation** or a **section**. Its result can contain Mustache **tags**.

**Interpolation lambda**

A **lambda** that takes no arguments. Its result is a **template** interpreted with the default delimiters before **interpolation**.

**Section lambda**

A **lambda** that receives the unrendered text between a **section**'s opening and closing **tags**. Its result is a **template** interpreted with the delimiters active when the **section** opened.

**Partial**

A named **template** included at a **tag** such as `{{>card}}` using the surrounding **context**.

**Partial provider**

A zero-argument callable that supplies the source of a **partial** or **parent** each time it is included.

**Parent**

A named **template** included through inheritance. The calling **template** can supply replacements for its **blocks**.

**Block**

A named region of a **template** with default content that the caller can override.

**Block override**

Replacement content supplied to a **parent** for one named **block**. The replacement uses the **context** at the block's location.

**Dynamic name**

A reference such as `*layout` that takes the name of a **partial** or **parent** from the **context**.

**Expansion depth**

The number of **partial**, **parent** and **lambda** expansions active at the same time. Successive rows of a **query section** and sibling inclusions reuse the same depth.
