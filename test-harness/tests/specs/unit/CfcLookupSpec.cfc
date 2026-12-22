component extends="testbox.system.BaseSpec" {
	function run() {
		describe( "CFC lookup", function(){
			beforeEach( function(){
				variables.engine = new models.Stubble();
				variables.person = new tests.resources.PublicDataFixture( "Grace" );
			} );

			it( "renders explicit closures without calling methods by name", function(){
				checkBoth( "{{erase}}{{greeting}} {{signoff}}", "Hello Bye" );
				expect( variables.person.calls ).toBe( 0 );
			} );

			it( "prefers public fields, then getX, then isX across generated and inherited getters", function(){
				checkBoth(
					"{{title}}/{{role}}/{{active}}/{{city}}/{{country}}/{{name}}",
					"field/admin/true/Paris/France/Grace"
				);
			} );

			it( "does not expose Java fields or bean getters", function(){
				var data = { point: createObject( "java", "java.awt.Point" ).init( 3, 4 ) };
				var source = "{{point.x}}|{{point.location.x}}|{{point.class.name}}";
				expect( variables.engine.render( source, data ) ).toBeWithCase( "||" );
				expect( variables.engine.compile( source ).render( data ) ).toBeWithCase( "||" );
			} );

			it( "skips inaccessible and parameterized getters without invoking missing-method handlers", function(){
				checkBoth(
					"{{secret}}{{internal}}{{optional}}{{required}}{{missing}}{{getName}}",
					""
				);
				expect( variables.person.calls ).toBe( 0 );
			} );

			it( "propagates the original getter exception", function(){
				expect( function(){
					variables.engine.render( "{{broken}}", variables.person );
				} ).toThrow( type = "Stubble.MockError", message = "Mock Error!" );
				expect( function(){
					variables.engine.compile( "{{person.broken}}" ).render( { person: variables.person } );
				} ).toThrow( type = "Stubble.MockError", message = "Mock Error!" );
			} );
		} );
	}

	private void function checkBoth( required string source, required string expected ) {
		expect( variables.engine.render( arguments.source, variables.person ) ).toBeWithCase( arguments.expected );
		expect( variables.engine.compile( arguments.source ).render( variables.person ) ).toBeWithCase( arguments.expected );

		var dotted = replace( arguments.source, "{{", "{{person.", "all" );
		var data = { person: variables.person };
		expect( variables.engine.render( dotted, data ) ).toBeWithCase( arguments.expected );
		expect( variables.engine.compile( dotted ).render( data ) ).toBeWithCase( arguments.expected );
	}
}
