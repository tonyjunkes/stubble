<cfsavecontent variable="message"><cfscript>
stubble = new models.Stubble( cacheMaxEntries = 20 );
greeting = stubble.compile( "{{> salutation}} {{name}}!" & chr( 10 ) );
writeOutput( greeting.render( data = { name: "Ada" }, partials = { salutation: "Hello" } ) );
writeOutput( greeting.render( data = { name: "Grace" }, partials = { salutation: "Welcome" } ) );
</cfscript></cfsavecontent>
<cfcontent type="text/plain; charset=utf-8" variable="#charsetDecode( message, 'utf-8' )#">
