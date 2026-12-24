/**
 * Stubble render() BDD Test
 */
component extends="testbox.system.BaseSpec" {
	function run( testResults, testBox ){
		describe( "Stubble render()", function(){
			beforeEach( function(){
				variables.stubble = new models.Stubble();
			} );

			it( "keeps overrides local to the selected parent call", function(){
				var source = "{{##custom}}{{<card}}{{$title}}{{name}}{{/title}}{{/card}}{{/custom}}"
					& "{{^custom}}{{<card}}{{/card}}{{/custom}}";
				var compiled = variables.stubble.compile( source );
				var partials = { card: "[{{$title}}Default{{/title}}]" };
				expect( compiled.render( { custom: true, name: "A" }, partials ) ).toBeWithCase( "[A]" );
				expect( compiled.render( {}, partials ) ).toBeWithCase( "[Default]" );
			} );

			it( "rejects retired view arguments on compiled renders", function(){
				var compiled = variables.stubble.compile( "{{name}}" );
				expect( function(){
					compiled.render( view = { name: "Ada" } );
				} ).toThrow( type = "Stubble.ArgumentException" );
			} );

			it( "restores the outer context after deeply nested compiled sections", function(){
				var source = repeatString( "{{##.}}", 160 ) & "{{.}}" & repeatString( "{{/.}}", 160 );
				var compiled = variables.stubble.compile( "{{##rows}}" & source & "{{/rows}}:{{title}}" );
				expect( compiled.render( { rows: [ "A", "B" ], title: "done" } ) ).toBeWithCase( "AB:done" );
			} );

			it( "passes named data into partials", function(){
				expect( variables.stubble.render(
					template = "{{> greeting}}",
					data = { name: "Ada" },
					partials = { greeting: "Hello {{name}}!" }
				) ).toBeWithCase( "Hello Ada!" );
			} );

			it( "rejects view even when data is also supplied", function(){
				expect( function(){
					variables.stubble.render( template = "{{name}}", view = { name: "Ada" } );
				} ).toThrow( "Stubble.ArgumentException", "view=.*data=" );

				expect( function(){
					variables.stubble.render( template = "{{name}}", view = {}, data = {} );
				} ).toThrow( "Stubble.ArgumentException", "view=.*data=" );
			} );

			it( "defaults omitted data and partials to empty structs", function(){
				expect( variables.stubble.render( "A{{name}}{{> missing}}B" ) ).toBeWithCase( "AB" );
				expect( variables.stubble.render(
					template = "{{> greeting}}", partials = { greeting: "Hello{{name}}!" }
				) ).toBeWithCase( "Hello!" );
			} );

			it( "escapes variables and preserves unescaped output", function(){
				var output = variables.stubble.render(
					"{{html}}|{{{html}}}|{{& html}}",
					{ html: "<b>x</b>" }
				);

				expect( output ).toBeWithCase( "&lt;b&gt;x&lt;&##x2f;b&gt;|<b>x</b>|<b>x</b>" );
			} );

			it( "escapes ampersands, angle brackets, quotes, and apostrophes", function(){
				var raw = '&<>"' & chr( 39 );
				var output = variables.stubble.render(
					"{{html}}",
					{ html: raw }
				);

				expect( output ).toBeWithCase( "&amp;&lt;&gt;&quot;&##x27;" );
			} );

			it( "renders dotted paths and numeric array indexes", function(){
				var output = variables.stubble.render(
					"{{user.name}}|{{users.2.name}}",
					{
						user: { name: "Ada" },
						users: [
							{ name: "Grace" },
							{ name: "Linus" }
						]
					}
				);

				expect( output ).toBeWithCase( "Ada|Linus" );
			} );

			it( "resolves values from CFC objects via dynamic path lookup", function(){
				var person = createObject( "component", "tests.resources.DynamicLookupFixture" )
					.init( "Ada", "Architect" );
				var output = variables.stubble.render(
					"{{person.name}}|{{person.role}}|{{person.missing}}",
					{ person: person }
				);

				expect( output ).toBeWithCase( "Ada|Architect|" );
			} );

			it( "rethrows object accessor errors instead of treating them as missing values", function(){
				var mockObject = {
					getCoolThing: () => {
						throw( type = "Stubble.MockError", message = "Mock Error!" );
					}
				};

				expect( function(){
					variables.stubble.render(
						"{{action.getCoolThing}}",
						{ action: mockObject }
					);
				} ).toThrow( type = "Stubble.MockError", message = "Mock Error!" );
			} );

			it( "falls back to parent context when a key is missing in the current item", function(){
				var output = variables.stubble.render(
					"{{##people}}{{name}}-{{title}};{{/people}}",
					{
						title: "Team",
						people: [
							{ name: "Ada" },
							{ name: "Linus" }
						]
					}
				);

				expect( output ).toBeWithCase( "Ada-Team;Linus-Team;" );
			} );

			it( "uses current context with dot lookups inside array sections", function(){
				var output = variables.stubble.render(
					"{{##items}}({{.}}){{/items}}",
					{ items: [ "a", "b", "c" ] }
				);

				expect( output ).toBeWithCase( "(a)(b)(c)" );
			} );

			it( "renders sections for struct contexts", function(){
				var output = variables.stubble.render(
					"{{##person}}{{name}}:{{role}}{{/person}}",
					{ person: { name: "Ada", role: "Engineer" } }
				);

				expect( output ).toBeWithCase( "Ada:Engineer" );
			} );

			it( "honors falsey values and inverted sections", function(){
				var output = variables.stubble.render(
					"{{##count}}C{{/count}}|{{##empty}}E{{/empty}}|{{^count}}NC{{/count}}|{{^empty}}NE{{/empty}}",
					{ count: 0, empty: "" }
				);

				expect( output ).toBeWithCase( "||NC|NE" );
			} );

			it( "handles empty arrays for sections and inverted sections", function(){
				var output = variables.stubble.render(
					"{{##items}}X{{/items}}|{{^items}}Y{{/items}}",
					{ items: [] }
				);

				expect( output ).toBeWithCase( "|Y" );
			} );

			it( "ignores comments and missing partials during rendering", function(){
				var output = variables.stubble.render(
					"A{{! comment }}{{> missing}}B",
					{},
					{}
				);

				expect( output ).toBeWithCase( "AB" );
			} );

			it( "renders partials from string and closure values", function(){
				var fromString = variables.stubble.render(
					"User: {{> row}}",
					{ name: "Ada" },
					{ row: "{{name}}" }
				);

				var fromClosure = variables.stubble.render(
					"User: {{> row}}",
					{ name: "Linus" },
					{
						row: function(){
							return "{{name}}";
						}
					}
				);

				expect( fromString ).toBeWithCase( "User: Ada" );
				expect( fromClosure ).toBeWithCase( "User: Linus" );
			} );

			it( "calls interpolation lambdas without injecting context", function(){
				var output = variables.stubble.render(
					"{{calc}}|{{greet}}|{{templateValue}}",
					{
						name: "Stubble",
						calc: function(){
							return 2 + 2;
						},
						greet: function( context = "Hi {{name}}" ){
							return arguments.context;
						},
						templateValue: function(){
							return "{{name}}";
						}
					}
				);

				expect( output ).toBeWithCase( "4|Hi Stubble|Stubble" );
			} );

			it( "passes only the raw body to section lambdas", function(){
				var output = variables.stubble.render(
					"{{##zero}}x{{/zero}}|{{##one}}Hi {{name}}{{/one}}|{{##two}}Hi {{name}}{{/two}}",
					{
						name: "Ada",
						zero: function(){
							return "{{name}}";
						},
						one: function( text ){
							return "<" & arguments.text & ">";
						},
						two: function( text, renderer = "[" ){
							return arguments.renderer & arguments.text & "]";
						}
					}
				);

				expect( output ).toBeWithCase( "Ada|<Hi Ada>|[Hi Ada]" );
			} );

			it( "expands each interpolation in the current context before applying the outer escape", function(){
				var calls = 0;
				var data = {
					name: "outer",
					row: { name: "<A>" },
					fn: function(){
						calls++;
						return calls & "{{{name}}}";
					}
				};
				var compiled = variables.stubble.compile( "{{##row}}{{= | | =}}|fn| |&fn| |^fn|never|/fn||/row|" );
				expect( compiled.render( data ) ).toBeWithCase( "1&lt;A&gt; 2<A> " );
				data.row.name = "&";
				expect( compiled.render( data ) ).toBeWithCase( "3&amp; 4& " );
				expect( calls ).toBe( 4 );
			} );

			it( "uses the section opening delimiters even when the body changes them", function(){
				var calls = 0;
				var compiled = variables.stubble.compile( "{{= | | =}}|##wrap||= {{ }} =|{{/wrap}}" );
				var data = {
					name: "Ada",
					wrap: function( body ){
						calls++;
						return calls & "|name|";
					}
				};
				expect( compiled.render( data ) ).toBeWithCase( "1Ada" );
				expect( compiled.render( data ) ).toBeWithCase( "2Ada" );
			} );

			it( "keeps plain lambda results out of the template cache", function(){
				var compiled = variables.stubble.compile( "{{fn}}{{##wrap}}x{{/wrap}}" );
				var data = { fn: () => "one", wrap: ( body ) => "two" };
				expect( compiled.render( data ) ).toBeWithCase( "onetwo" );
				expect( variables.stubble.getCacheStats().currentEntries ).toBe( 1 );
			} );

			it( "propagates application exceptions from both lambda forms", function(){
				var data = { fn: function(){
					throw( type = "App.LambdaFailure", message = "application error" );
				} };
				for ( var source in [ "{{fn}}", "{{##fn}}body{{/fn}}" ] ) {
					var compiled = variables.stubble.compile( source );
					expect( function(){ compiled.render( data ); } )
						.toThrow( type = "App.LambdaFailure", regex = "application error" );
				}
			} );

			it( "returns empty output for missing variables and sections", function(){
				var output = variables.stubble.render(
					"A{{missing}}B{{##unknown}}X{{/unknown}}C",
					{}
				);

				expect( output ).toBeWithCase( "ABC" );
			} );
		} );
	}
}
