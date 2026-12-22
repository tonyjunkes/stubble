<cfscript>
renderer = new modules.stubble.models.Stubble();
greeting = renderer.compile("Hello {{name}}!");
writeOutput(serializeJSON([
    getMetadata(renderer).path,
    getMetadata(greeting).path,
    renderer.render("Welcome {{name}}", { name: "Ada" }),
    greeting.render({ name: "Ada" }),
    greeting.render({ name: "Grace" })
]));
</cfscript>
