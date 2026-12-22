# Render CFML queries as rows in ordinary Mustache sections

Stubble 1.0 renders a query section once even when the query is empty, and direct interpolation can expose the entire result as JSON or raise a conversion error depending on the engine. Stubble 2.0 treats each row as a context in an ordinary section, lets an empty query select the inverted section and renders direct query interpolation as empty text. This lets CFML callers pass a query without converting it to an array, while keeping the same template usable with an array of records.

Reading a query must preserve its current row and contents. Column lookup uses the query's native naming rules, and missing columns can fall back to the surrounding context.
