component extends="testbox.system.BaseSpec" {
	/**
	 * Register one TestBox example per upstream case. The category and ordinal distinguish
	 * duplicate titles. Each example checks both render paths with fresh lambda state.
	 *
	 * @category Fixture category without the optional specification prefix or file extension.
	 */
	function runCategory( required string category ){
		var categoryName = arguments.category;
		var fileName = listFind( "dynamic-names,inheritance,lambdas", categoryName ) ? "~" & categoryName : categoryName;
		var path = expandPath( "/tests/resources/mustache-spec/#fileName#.json" );
		var examples = deserializeJSON( fileRead( path, "utf-8" ) ).tests;

		describe( categoryName, function(){
			for ( var ordinal = 1; ordinal <= arrayLen( examples ); ordinal++ ) {
				var example = examples[ ordinal ];
				var identity = "#categoryName# #ordinal# - #example.name#";
				it(
					title = identity,
					labels = [ identity ],
					data = { example: example, category: categoryName },
					body = function( data ){
						var fixture = arguments.data.example;
						var engine = new models.Stubble();
						var partials = structKeyExists( fixture, "partials" ) ? fixture.partials : {};
						for ( var mode in [ "direct", "compiled" ] ) {
							var templateData = fixture.data;
							if ( arguments.data.category == "lambdas" ) {
								// Multiple Calls keeps a counter. Give each render its own closure.
								templateData = duplicate( templateData );
								templateData.lambda = lambdaFor( fixture.name );
							}
							var actual = mode == "direct"
								? engine.render( fixture.template, templateData, partials )
								: engine.compile( fixture.template ).render( templateData, partials );
							if ( compare( actual, fixture.expected ) != 0 ) {
								fail( "#mode# expected #serializeJSON( fixture.expected )# but received #serializeJSON( actual )#" );
							}
						}
					}
				);
			}
		} );
	}

	/**
	 * Adapt an upstream lambda example to a CFML closure. Each call creates independent
	 * state for examples that count invocations.
	 *
	 * @name Exact title from the upstream lambda fixture.
	 */
	private function lambdaFor( required string name ){
		switch ( arguments.name ) {
			case "Interpolation":
				return () => "world";
			case "Interpolation - Expansion":
				return () => "{{planet}}";
			case "Interpolation - Alternate Delimiters":
				return () => "|planet| => {{planet}}";
			case "Interpolation - Multiple Calls":
				var calls = 0;
				return function(){
					calls++;
					return calls;
				};
			case "Escaping":
				return () => ">";
			case "Section":
				return ( text ) => compare( text, "{{x}}" ) == 0 ? "yes" : "no";
			case "Section - Expansion":
				return ( text ) => text & "{{planet}}" & text;
			case "Section - Alternate Delimiters":
				return ( text ) => text & "{{planet}} => |planet|" & text;
			case "Section - Multiple Calls":
				return ( text ) => "__" & text & "__";
			case "Inverted Section":
				return () => false;
			default:
				throw( message = "Missing CFML adapter for upstream lambda #arguments.name#" );
		}
	}
}
