/**
 * Stubble file template BDD Test
 */
component extends="testbox.system.BaseSpec" {
	function run( testResults, testBox ){
		describe( "Stubble file templates", function(){
			beforeEach( function(){
				variables.stubble = new models.Stubble();
			} );

			it( "reuses application-loaded source with fresh data and partials", function(){
				var source = trim( readTemplateFixture( "FileTemplateMain.mustache" ) );
				var compiled = variables.stubble.compile( source );
				var data = { name: "Ada" };
				var partials = { body: "[{{name}}]" };

				expect( compiled.render( data, partials ) ).toBeWithCase( "Header|[Ada]|Footer" );
				expect( compiled.render( data, partials ) ).toBeWithCase( variables.stubble.render( source, data, partials ) );
				expect( compiled.render( { name: "Bo" }, { body: "({{name}})" } ) ).toBeWithCase( "Header|(Bo)|Footer" );
				expect( compiled.render() ).toBeWithCase( "Header||Footer" );
				expect( compiled.render( partials = partials ) ).toBeWithCase( "Header|[]|Footer" );
			} );

			it( "validates source at compilation without render data", function(){
				var invalid = readTemplateFixture( "SyntaxInvalid.mustache" );
				expect( function(){
					variables.stubble.compile( invalid );
				} ).toThrow( type = "Stubble.SyntaxException" );
				expect( function(){
					variables.stubble.compile( "{{##a}}{{/b}}" );
				} ).toThrow( type = "Stubble.SyntaxException" );
			} );

			it( "renders sections and a partial from a compiled file", function(){
				var compiled = variables.stubble.compile( trim( readTemplateFixture( "SyntaxValid.mustache" ) ) );
				var partials = { itemPartial: "!" };
				expect( compiled.render( { name: "Ada", items: [ "X", "Y" ] }, partials ) ).toBeWithCase( "Hello Ada XY !" );
				expect( compiled.render( { name: "Ada" }, partials ) ).toBeWithCase( "Hello Ada none !" );
			} );

			it( "throws syntax errors for invalid mustache template files", function(){
				var template = trim( readTemplateFixture( "SyntaxInvalid.mustache" ) );

				expect( function(){
					variables.stubble.render( template, {} );
				} ).toThrow( type = "Stubble.SyntaxException" );
			} );

			it( "renders nested partial inclusions from mustache files", function(){
				var template = trim( readTemplateFixture( "FileTemplateMain.mustache" ) );
				var output   = variables.stubble.render(
					template,
					{ name: "Ada", role: "Engineer" },
					{
						body: trim( readTemplateFixture( "FileTemplateBody.mustache" ) ),
						badge: trim( readTemplateFixture( "FileTemplateBadge.mustache" ) )
					}
				);

				expect( output ).toBeWithCase( "Header|Name: Ada [Engineer]|Footer" );
			} );
		} );
	}

	private string function readTemplateFixture(required string fileName){
		return fileRead( expandPath( "/tests/resources/templates/#arguments.fileName#" ) );
	}
}
