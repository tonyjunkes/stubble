<cfscript>
	rootPath = getDirectoryFromPath( getCurrentTemplatePath() );
	this.mappings[ "/root" ] = rootPath;
	checkoutPath = createObject( "java", "java.io.File" ).init( rootPath ).getParent();
	this.mappings[ "/#request.MODULE_NAME#" ] = checkoutPath;
</cfscript>
