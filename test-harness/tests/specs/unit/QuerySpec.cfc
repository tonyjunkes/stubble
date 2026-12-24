component extends="testbox.system.BaseSpec" {
	private void function expectBoth( string source, struct data, string expected ){
		var engine = new models.Stubble();
		expect( engine.render( source, data ) ).toBeWithCase( expected );
		expect( engine.compile( source ).render( data ) ).toBeWithCase( expected );
	}

	private numeric function cursorOf( query rows ){
		return structKeyExists( server, "boxlang" ) ? queryCurrentRow( rows ) : rows.currentRow;
	}

	function run( testResults, testBox ){
		describe( "Query sections", function(){
			it( "renders rows in order with native column names and surrounding context", function(){
				var people = queryNew( "displayName", "varchar", [ [ "Ada" ], [ "Lin" ] ] );
				var source = "{{##people}}{{team}}/{{DISPLAYNAME}};{{/people}}{{^people}}empty{{/people}}";
				expectBoth( source, { people: people, team: "A" }, "A/Ada;A/Lin;" );
				expectBoth( source, { people: [ { displayName: "Ada" }, { displayName: "Lin" } ], team: "A" }, "A/Ada;A/Lin;" );
			} );

			it( "reads columns named like metadata or containing commas without moving the cursor", function(){
				for ( var field in [ "recordCount", "currentRow", "columnList", "a,b" ] ) {
					// Adobe rejects commas in queryAddColumn, but accepts them in serialized queries.
					var rows = deserializeJSON( '{"COLUMNS":["#field#"],"DATA":[["abc"]]}', false );
					var source = "{{##rows}}[{{" & field & "}}]{{/rows}}";
					var engine = new models.Stubble();
					var initialRow = cursorOf( rows );
					expect( engine.render( source, { rows: rows } ) ).toBeWithCase( "[abc]" );
					expect( cursorOf( rows ) ).toBe( initialRow );
					expect( engine.compile( source ).render( { rows: rows } ) ).toBeWithCase( "[abc]" );
					expect( cursorOf( rows ) ).toBe( initialRow );
				}
			} );

			it( "selects only the inverted section for an empty query", function(){
				expectBoth(
					"{{##people}}row{{/people}}{{^people}}{{title}}{{/people}}",
					{ people: queryNew( "name" ), title: "empty" },
					"empty"
				);
			} );

			it( "keeps null cells blank and shadows outer fields", function(){
				var people = queryNew( "name,note", "varchar,varchar" );
				queryAddRow( people );
				querySetCell( people, "name", "Ada", 1 );
				querySetCell( people, "note", javaCast( "null", "" ), 1 );
				expectBoth(
					"{{##people}}{{name}}:{{note}}{{^note}}none{{/note}}{{/people}}",
					{ people: people, note: "outer" },
					"Ada:none"
				);
			} );

			it( "exposes only row fields without query indexing or implicit metadata", function(){
				expectBoth(
					"{{people}}{{&people}}{{{people}}}{{people.1.name}}{{people.recordCount}}" &
					"{{##people}}[{{.}}{{name}}{{currentRow}}{{recordCount}}{{columnList}}{{first}}{{last}}]{{/people}}",
					{ people: queryNew( "name", "varchar", [ [ "Ada" ] ] ) },
					"[Ada]"
				);
			} );

			it( "preserves an active cursor and contents on success and failure", function(){
				var people = queryNew( "name", "varchar", [ [ "Ada" ], [ "Lin" ] ] );
				var engine = new models.Stubble();
				var source = "{{##people}}{{name}}{{>suffix}}{{/people}}";
				var compiled = engine.compile( source );
				var data = { people: people };
				var failing = { suffix: function(){ throw( type = "QuerySpec.Failure", message = "stop" ); } };
				var checkQuery = function( cursor ){
					expect( arguments.cursor ).toBe( 2 );
					expect( people.recordCount ).toBe( 2 );
					expect( people.name[ 1 ] ).toBeWithCase( "Ada" );
					expect( people.name[ 2 ] ).toBeWithCase( "Lin" );
				};
				cfloop( query = "people", startRow = 2 ){
					expect( people.currentRow ).toBe( 2, "before rendering" );
					expect( engine.render( source, data ) ).toBeWithCase( "AdaLin" );
					checkQuery( people.currentRow );
					expect( compiled.render( data ) ).toBeWithCase( "AdaLin" );
					checkQuery( people.currentRow );
					expect( function(){ engine.render( source, data, failing ); } ).toThrow( "QuerySpec.Failure" );
					checkQuery( people.currentRow );
					expect( function(){ compiled.render( data, failing ); } ).toThrow( "QuerySpec.Failure" );
					checkQuery( people.currentRow );
				}
			} );
		} );
	}
}
