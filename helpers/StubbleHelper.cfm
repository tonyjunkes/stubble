<cfscript>
	string function renderMustache(required string template, any data = {}, struct partials = {}) {
		return wirebox.getInstance("Stubble@stubble").render(argumentCollection = arguments);
	}
</cfscript>
