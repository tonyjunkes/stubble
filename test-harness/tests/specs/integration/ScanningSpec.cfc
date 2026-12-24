component extends="testbox.system.BaseSpec" {
	function run(){
		describe( "Template scanning", function(){
			it( "changes just the opening delimiter without consuming the old closing delimiter", function(){
				var engine = new models.Stubble( cacheEnabled = false );
				var source = "{{=<< }}=}}<<name}}";
				var data = { name: "Ada" };
				expect( engine.render( source, data ) ).toBeWithCase( "Ada" );
				expect( engine.compile( source ).render( data ) ).toBeWithCase( "Ada" );
			} );

			it( "reports the opening position of lexical errors across line endings", function(){
				var engine = new models.Stubble();
				for ( var newline in [ chr( 10 ), chr( 13 ), chr( 13 ) & chr( 10 ) ] ) {
					for ( var tag in [ "{{=<< >>}}", "{{=bad=}}", "{{=a b c=}}", "{{=a b=", "{{name", "{{{name}}" ] ) {
						var source = "A" & newline & "  {{! comment }}" & newline & "xy" & tag;
						expect( function(){
							engine.compile( source );
						} ).toThrow( type = "Stubble.SyntaxException", regex = "line 3, column 3" );
						expect( function(){
							engine.render( source );
						} ).toThrow( type = "Stubble.SyntaxException", regex = "line 3, column 3" );
					}
				}
			} );

			it( "switches just the closer and restores default tags among literal braces", function(){
				var engine = new models.Stubble( cacheEnabled = false );
				var source = "{ {{= {{ >> =}}{{name>> } {{= {{ }} =>>{{{name}}}!";
				var data = { name: "<Ada>" };
				var expected = "{ &lt;Ada&gt; } <Ada>!";
				expect( engine.render( source, data ) ).toBeWithCase( expected );
				expect( engine.compile( source ).render( data ) ).toBeWithCase( expected );
			} );

			it( "renders comments, partials, sections and inverted tags in order", function(){
				var source = "{{! note}}{{> row}}{{##items}}A{{/items}}{{^empty}}B{{/empty}}";
				var engine = new models.Stubble();
				expect( engine.render( source, { items: true }, { row: "R" } ) ).toBeWithCase( "RAB" );
				var compiled = engine.compile( source );
				expect( compiled.render( { items: true }, { row: "R" } ) ).toBeWithCase( "RAB" );
			} );
		} );
	}
}
