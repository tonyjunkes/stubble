component extends="testbox.system.BaseSpec" {
	function run(){
		describe( "Template compilation", function(){
			it( "reports both positions when case differs inside a false section", function(){
				var engine = new models.Stubble();
				var source = "{{##off}}" & chr( 13 ) & chr( 10 ) & " {{##Row}}" & chr( 10 ) & "  {{/row}}{{/off}}";
				for ( var location in [ "line 2, column 2", "line 3, column 3" ] ) {
					expect( function(){ engine.compile( source ); } ).toThrow( type = "Stubble.SyntaxException", regex = location );
					expect( function(){ engine.render( source, { off: false } ); } ).toThrow( type = "Stubble.SyntaxException", regex = location );
				}
			} );

			it( "rejects empty path segments and hash closing shorthand before rendering", function(){
				var engine = new models.Stubble();
				for ( var invalid in [ "{{.a}}", "{{&a.}}", "{{{a..b}}}", "{{##a..b}}{{/a..b}}", "{{^a.}}{{/a.}}", "{{>*a..b}}", "{{<*a.}}{{/*a.}}", "{{##a}}{{/##a}}", "{{}}" ] ) {
					var source = "{{##off}}" & chr( 13 ) & " " & invalid & "{{/off}}";
					expect( function(){ engine.compile( source ); } ).toThrow( type = "Stubble.SyntaxException", regex = "line 2" );
					expect( function(){ engine.render( source ); } ).toThrow( type = "Stubble.SyntaxException", regex = "line 2" );
				}
			} );

			it( "checks supplied source only when reached and reports the resolved name", function(){
				var engine = new models.Stubble();
				for ( var inclusion in [ "{{>*which}}", "{{<card}}{{/card}}" ] ) {
					var source = "{{##show}}" & inclusion & "{{/show}}";
					var compiled = engine.compile( source );
					var data = { show: true, which: "card" };
					for ( var bad in [ "{{/wrong}}", "{{missing", "{{##open}}" ] ) {
						var partials = { card: "x" & chr( 10 ) & " y" & bad };
						expect( compiled.render( {}, partials ) ).toBeWithCase( "" );
						expect( function(){ compiled.render( data, partials ); } ).toThrow( type = "Stubble.SyntaxException", regex = "card.*line 2, column 3" );
						expect( function(){ engine.render( source, data, partials ); } ).toThrow( type = "Stubble.SyntaxException", regex = "card.*line 2, column 3" );
					}
					expect( compiled.render( data, { card: "ok" } ) ).toBeWithCase( "ok" );
				}
			} );

			it( "uses original columns in indented supplied templates", function(){
				var engine = new models.Stubble();
				for ( var source in [ "   {{>row}}", "   {{<row}}{{/row}}" ] ) {
					for ( var bad in [ "{{/wrong}}", "{{missing" ] ) {
						expect( function(){ engine.render( source, {}, { row: "x" & chr( 10 ) & " " & bad } ); } )
							.toThrow( type = "Stubble.SyntaxException", regex = "row.*line 2, column 2" );
					}
				}
			} );

			it( "matches block overrides by exact name", function(){
				var engine = new models.Stubble();
				var source = "{{<page}}{{$Title}}A{{/Title}}{{$title}}B{{/title}}{{/page}}";
				var partials = { page: "{{$Title}}X{{/Title}}{{$title}}Y{{/title}}" };
				expect( engine.compile( source ).render( {}, partials ) ).toBeWithCase( "AB" );
			} );

			it( "passes the exact original body to section lambdas on repeated renders", function(){
				var engine = new models.Stubble();
				var captured = [];
				var data = { wrap: function( body ){ arrayAppend( captured, body ); return "ok"; } };
				for ( var body in [ "", chr( 13 ) & chr( 10 ) & "  {{! note}}" & chr( 10 ) & "{{##inner}}{{.}}{{/inner}}" ] ) {
					var source = "{{##wrap}}" & body & "{{/wrap}}";
					var compiled = engine.compile( source );
					expect( compiled.render( data ) ).toBeWithCase( "ok" );
					expect( captured[ arrayLen( captured ) ] ).toBeWithCase( body );
					expect( engine.render( source, data ) ).toBeWithCase( "ok" );
					expect( captured[ arrayLen( captured ) ] ).toBeWithCase( body );
				}
			} );
		} );
	}
}
