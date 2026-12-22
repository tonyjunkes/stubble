<cfsavecontent variable="message"><cfscript>
stubble = new models.Stubble();
writeOutput( stubble.render( "Hello {{name}}!", { name: "Ada & Co" } ) & chr( 10 ) );
</cfscript></cfsavecontent>
<cfcontent type="text/plain; charset=utf-8" variable="#charsetDecode( message, 'utf-8' )#">
