component extends="testbox.system.BaseSpec" {
	function run( testResults, testBox ){
		describe( "Render-time partials and parents", function(){
			beforeEach( function(){
				variables.stubble = new models.Stubble();
			} );

			it( "evaluates each selector once as an interpolation lambda", function(){
				var source = "{{>*choice}}|{{<*choice}}{{/*choice}}";
				var compiled = variables.stubble.compile( source );
				var calls = 0;
				var data = {
					choice: function(){
						expect( structCount( arguments ) ).toBe( 0 );
						calls++;
						return "{{key}}";
					},
					key: "card"
				};
				var partials = { card: "A", layout: "B" };
				expect( variables.stubble.render( source, data, partials ) ).toBeWithCase( "A|A" );
				expect( compiled.render( data, partials ) ).toBeWithCase( "A|A" );
				data.key = "layout";
				expect( compiled.render( data, partials ) ).toBeWithCase( "B|B" );
				expect( calls ).toBe( 6 );
			} );

			it( "rejects non-string sources only when selected", function(){
				var source = "{{<*choice}}{{/*choice}}";
				var compiled = variables.stubble.compile( source );
				var partials = { bad: 42, good: "42" };
				expect( compiled.render( { choice: "good" }, partials ) ).toBeWithCase( "42" );
				expect( function(){
					compiled.render( { choice: "bad" }, partials );
				} ).toThrow( type = "Stubble.PartialException", regex = "bad" );
				expect( function(){
					variables.stubble.render( "{{>bad}}", {}, { bad: function(){ return []; } } );
				} ).toThrow( type = "Stubble.PartialException", regex = "bad" );
			} );

			it( "calls a file provider for every static and dynamic inclusion even on cache hits", function(){
				var source = "{{>card}}{{>*key}}{{<card}}{{/card}}{{<*key}}{{/*key}}";
				var compiled = variables.stubble.compile( source );
				var calls = 0;
				var partials = {
					card: function(){
						expect( structCount( arguments ) ).toBe( 0 );
						calls++;
						return trim( fileRead( expandPath( "/tests/resources/templates/FileTemplateBadge.mustache" ) ) ) & calls;
					}
				};
				var data = { key: "Card", role: "X" };
				expect( variables.stubble.render( source, data, partials ) ).toBeWithCase( "[X]1[X]2[X]3[X]4" );
				calls = 0;
				expect( compiled.render( data, partials ) ).toBeWithCase( "[X]1[X]2[X]3[X]4" );
				expect( compiled.render( data, { card: "!" } ) ).toBeWithCase( "!!!!" );
			} );

			it( "skips missing selectors and inclusions without touching unused sources", function(){
				var source = "{{>*key}}|{{<*key}}{{/*key}}|{{>absent}}|{{<absent}}{{/absent}}";
				var compiled = variables.stubble.compile( source );
				var partials = {
					unused: "{{",
					other: function(){ throw( type = "App.Unused" ); }
				};
				expect( variables.stubble.render( source, {}, partials ) ).toBeWithCase( "|||" );
				expect( compiled.render( { key: "absent" }, partials ) ).toBeWithCase( "|||" );
				expect( compiled.render( { key: "" }, partials ) ).toBeWithCase( "|||" );
			} );

			it( "identifies the selected source on syntax errors and preserves application failures", function(){
				var data = { key: "broken" };
				var invalid = { broken: function(){ return "{{"; } };
				var failing = { broken: function(){ throw( type = "App.Source", message = "offline" ); } };
				for ( var source in [ "{{>*key}}", "{{<*key}}{{/*key}}" ] ) {
					var compiled = variables.stubble.compile( source );
					expect( function(){
						compiled.render( data, invalid );
					} ).toThrow( type = "Stubble.SyntaxException", regex = "broken" );
					expect( function(){
						variables.stubble.render( source, data, failing );
					} ).toThrow( type = "App.Source", regex = "offline" );
				}
			} );
		} );
	}
}
