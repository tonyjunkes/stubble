component extends="testbox.system.BaseSpec" {
	function run( testResults, testBox ){
		describe( "Stubble section lambdas", function(){
			it( "Section - Alternate Delimiters Without Default Delimiter: Lambda results parse when only the current delimiter is present.", function(){
				var engine = new models.Stubble();
				var source = "{{= | | =}}<|##lambda|-|/lambda|>";
				var data = {
					planet: "Earth",
					lambda: function( text ){
						return arguments.text & "|planet|" & arguments.text;
					}
				};
				expect( engine.render( source, data ) ).toBeWithCase( "<-Earth->" );
				expect( engine.compile( source ).render( data ) ).toBeWithCase( "<-Earth->" );
			} );
		} );
	}
}
