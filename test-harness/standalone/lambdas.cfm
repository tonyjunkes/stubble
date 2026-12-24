<cfsavecontent variable="message"><cfscript>
stubble = new models.Stubble();
data = {
    name: "Ada",
    greeting: function() { return "Hello {{name}}!"; },
    wrap: function( body ) { return "[" & arguments.body & "]"; }
};
writeOutput( stubble.render( "{{greeting}}", data ) & chr( 10 ) );
writeOutput( stubble.render( "{{##wrap}}Hello {{name}}{{/wrap}}", data ) & chr( 10 ) );
</cfscript></cfsavecontent>
<cfcontent type="text/plain; charset=utf-8" variable="#charsetDecode( message, 'utf-8' )#">
