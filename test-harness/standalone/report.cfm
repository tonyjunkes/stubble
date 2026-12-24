<cfsavecontent variable="message"><cfscript>
stubble = new models.Stubble();
people = queryNew( "name", "varchar", [ [ "Ada & Co" ], [ "Grace" ] ] );
folder = getDirectoryFromPath( getCurrentTemplatePath() );
template = fileRead( folder & "report.mustache", "utf-8" );
partials = {
    page: fileRead( folder & "page.mustache", "utf-8" ),
    row: fileRead( folder & "row.mustache", "utf-8" )
};
writeOutput( stubble.render( template, { people: people }, partials ) );
</cfscript></cfsavecontent>
<cfcontent type="text/plain; charset=utf-8" variable="#charsetDecode( message, 'utf-8' )#">
