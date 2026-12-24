<cfscript>
message = prc.greeting & chr( 10 ) & renderMustache( template = "View: {{name}}", data = prc.person ) & chr( 10 );
</cfscript>
<cfcontent type="text/plain; charset=utf-8" variable="#charsetDecode( message, 'utf-8' )#">
