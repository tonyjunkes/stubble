/**
 * ContextResolver BDD Test
 */
component extends="testbox.system.BaseSpec" {
	function run( testResults, testBox ){
		describe( "ContextResolver", function(){
			beforeEach( function(){
				variables.resolver = createObject( "component", "models.ContextResolver" );
			} );

			describe( "lookup()", function(){
				it( "returns the current context for dot lookups", function(){
					var result = variables.resolver.lookup( ".", [ "root", "current" ] );

					expect( result.found ).toBeTrue();
					expect( result.value ).toBeWithCase( "current" );
				} );

				it( "falls back through parent contexts for simple names", function(){
					var result = variables.resolver.lookup(
						"title",
						[
							{ title: "Team" },
							{ name: "Ada" }
						]
					);

					expect( result.found ).toBeTrue();
					expect( result.value ).toBeWithCase( "Team" );
				} );

				it( "resolves dotted names from the nearest context with the first part", function(){
					var result = variables.resolver.lookup(
						"user.profile.name",
						[
							{ user: { profile: { name: "Ada" } } },
							{ other: "value" }
						]
					);

					expect( result.found ).toBeTrue();
					expect( result.value ).toBeWithCase( "Ada" );
				} );

				it( "selects the current item and searches outward only for the first segment", function(){
					var engine = new models.Stubble();
					var data = {
						person: { name: "outer" },
						team: { name: "team" },
						child: { person: {}, items: [ "current" ] }
					};
					var source = "{{##child}}{{##items}}{{.}}|{{TEAM.name}}|{{person.name}}{{/items}}{{/child}}";
					expect( engine.render( source, data ) ).toBeWithCase( "current|team|" );
					expect( engine.compile( source ).render( data ) ).toBeWithCase( "current|team|" );
				} );

				it( "accepts only canonical in-range array indexes while preserving literal struct keys", function(){
					var engine = new models.Stubble();
					var data = { items: [ "one", "two" ], keys: { "01": "a", "+1": "b", "1e0": "c" } };
					var source = "{{items.1}}{{items.2}}|{{items.0}}{{items.01}}{{items.+1}}{{items.1e0}}" &
						"{{items.-1}}{{items.1.5}}{{items.3}}{{items.999999999999999999999}}|" &
						"{{keys.01}}{{keys.+1}}{{keys.1e0}}";
					expect( engine.render( source, data ) ).toBeWithCase( "onetwo||abc" );
					expect( engine.compile( source ).render( data ) ).toBeWithCase( "onetwo||abc" );
				} );

				it( "resolves numeric array indexes in dotted paths", function(){
					var result = variables.resolver.lookup(
						"users.2.name",
						[
							{
								users: [
									{ name: "Ada" },
									{ name: "Grace" }
								]
							}
						]
					);

					expect( result.found ).toBeTrue();
					expect( result.value ).toBeWithCase( "Grace" );
				} );

				it( "returns missing for broken dotted chains", function(){
					var result = variables.resolver.lookup(
						"a.b.c",
						[ { a: {} } ]
					);

					expect( result.found ).toBeFalse();
					expect( result.value ).toBeWithCase( "" );
				} );

				it( "does not fall back when a dotted chain breaks after the first part resolves", function(){
					var result = variables.resolver.lookup(
						"user.profile.name",
						[
							{ user: { profile: { name: "Ada" } } },
							{ user: "wrong" }
						]
					);

					expect( result.found ).toBeFalse();
					expect( result.value ).toBeWithCase( "" );
				} );

				it( "resolves CFC public fields", function(){
					var publicFixture = createObject( "component", "tests.resources.DynamicLookupFixture" )
						.init( "Ada", "Architect" );

					var publicResult = variables.resolver.lookup( "person.role", [ { person: publicFixture } ] );

					expect( publicResult.found ).toBeTrue();
					expect( publicResult.value ).toBeWithCase( "Architect" );
				} );

				it( "resolves explicit CFC accessors", function(){
					var accessorFixture = createObject( "component", "tests.resources.AccessorLookupFixture" )
						.init( "Grace" );

					var getterResult = variables.resolver.lookup( "person.name", [ { person: accessorFixture } ] );
					var booleanResult = variables.resolver.lookup( "person.active", [ { person: accessorFixture } ] );

					expect( getterResult.found ).toBeTrue();
					expect( getterResult.value ).toBeWithCase( "Grace" );
					expect( booleanResult.found ).toBeTrue();
					expect( booleanResult.value ).toBeTrue();
				} );

				it( "returns missing for absent CFC accessors", function(){
					var fixture = createObject( "component", "tests.resources.AccessorLookupFixture" )
						.init( "Grace" );
					var result = variables.resolver.lookup( "person.missing", [ { person: fixture } ] );

					expect( result.found ).toBeFalse();
					expect( result.value ).toBeWithCase( "" );
				} );

				it( "rethrows errors from resolved function values when rendered as lambdas", function(){
					var stubble = new models.Stubble();

					expect( function(){
						stubble.render(
							"{{action.getCoolThing}}",
							{
								action: {
									getCoolThing: function(){
										throw( type = "Stubble.MockError", message = "Mock Error!" );
									}
								}
							}
						);
					} ).toThrow( type = "Stubble.MockError", message = "Mock Error!" );
				} );
			} );
		} );
	}
}
