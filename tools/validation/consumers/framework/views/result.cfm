<cfscript>
arrayAppend(prc.results, renderMustache("Hello {{name}}!", { name: "ColdBox" }));
writeOutput(serializeJSON(prc.results));
</cfscript>
