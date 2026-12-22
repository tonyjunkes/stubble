/**
 * Scanner BDD Test
 */
component extends="testbox.system.BaseSpec" {
	function run( testResults, testBox ){
		describe( "Scanner", function(){
			beforeEach( function(){
				variables.scanner = createObject( "component", "models.Scanner" );
			} );

			describe( "scan()", function(){
				it( "returns empty array for empty template", function(){
					var tokens = variables.scanner.scan( "" );
					expect( tokens ).toBeEmpty();
				} );

				it( "scans plain text", function(){
					var tokens = variables.scanner.scan( "Hello" );

					expect( tokens ).toHaveLength( 1 );
					expect( tokens[ 1 ].type ).toBeWithCase( "text" );
					expect( tokens[ 1 ].value ).toBeWithCase( "Hello" );
					expect( tokens[ 1 ].startPos ).toBe( 1 );
					expect( tokens[ 1 ].endPos ).toBe( 5 );
				} );

				it( "scans a variable tag", function(){
					var tokens = variables.scanner.scan( "{{userName}}" );

					expect( tokens ).toHaveLength( 1 );
					expect( tokens[ 1 ].type ).toBeWithCase( "variable" );
					expect( tokens[ 1 ].name ).toBeWithCase( "userName" );
					expect( tokens[ 1 ].openDelimiter ).toBeWithCase( "{{" );
					expect( tokens[ 1 ].closeDelimiter ).toBeWithCase( "}}" );
				} );

				it( "scans text before and after a variable tag", function(){
					var tokens = variables.scanner.scan( "Hi {{name}}!" );

					expect( tokens ).toHaveLength( 3 );
					expect( tokens[ 1 ].type ).toBeWithCase( "text" );
					expect( tokens[ 1 ].value ).toBeWithCase( "Hi " );
					expect( tokens[ 2 ].type ).toBeWithCase( "variable" );
					expect( tokens[ 2 ].name ).toBeWithCase( "name" );
					expect( tokens[ 3 ].type ).toBeWithCase( "text" );
					expect( tokens[ 3 ].value ).toBeWithCase( "!" );
				} );

				it( "scans unescaped with ampersand", function(){
					var tokens = variables.scanner.scan( "{{& html}}" );

					expect( tokens ).toHaveLength( 1 );
					expect( tokens[ 1 ].type ).toBeWithCase( "unescaped" );
					expect( tokens[ 1 ].name ).toBeWithCase( "html" );
				} );

				it( "scans triple mustache as unescaped", function(){
					var tokens = variables.scanner.scan( "{{{html}}}" );

					expect( tokens ).toHaveLength( 1 );
					expect( tokens[ 1 ].type ).toBeWithCase( "unescaped" );
					expect( tokens[ 1 ].name ).toBeWithCase( "html" );
				} );

				it( "scans comment tags", function(){
					var tokens = variables.scanner.scan( "{{! a comment }}" );

					expect( tokens ).toHaveLength( 1 );
					expect( tokens[ 1 ].type ).toBeWithCase( "comment" );
				} );

				it( "scans partial tags", function(){
					var tokens = variables.scanner.scan( "A{{> header}}B" );

					expect( tokens ).toHaveLength( 3 );
					expect( tokens[ 2 ].type ).toBeWithCase( "partial" );
					expect( tokens[ 2 ].name ).toBeWithCase( "header" );
				} );

				it( "scans section start and end tags", function(){
					var tokens = variables.scanner.scan( "{{##items}}X{{/items}}" );

					expect( tokens ).toHaveLength( 3 );
					expect( tokens[ 1 ].type ).toBeWithCase( "section_start" );
					expect( tokens[ 1 ].name ).toBeWithCase( "items" );
					expect( tokens[ 3 ].type ).toBeWithCase( "section_end" );
					expect( tokens[ 3 ].name ).toBeWithCase( "items" );
				} );

				it( "scans inverted section tags", function(){
					var tokens = variables.scanner.scan( "{{^empty}}fallback{{/empty}}" );

					expect( tokens ).toHaveLength( 3 );
					expect( tokens[ 1 ].type ).toBeWithCase( "inverted_start" );
					expect( tokens[ 1 ].name ).toBeWithCase( "empty" );
				} );

				it( "scans block tags", function(){
					var tokens = variables.scanner.scan( "{{$title}}default{{/title}}" );

					expect( tokens ).toHaveLength( 3 );
					expect( tokens[ 1 ].type ).toBeWithCase( "block_start" );
					expect( tokens[ 1 ].name ).toBeWithCase( "title" );
				} );

				it( "scans parent tags", function(){
					var tokens = variables.scanner.scan( "{{<layout}}content{{/layout}}" );

					expect( tokens ).toHaveLength( 3 );
					expect( tokens[ 1 ].type ).toBeWithCase( "parent_start" );
					expect( tokens[ 1 ].name ).toBeWithCase( "layout" );
				} );

				it( "preserves ## prefix from closing tags", function(){
					var tokens = variables.scanner.scan( "{{##items}}X{{/##items}}" );

					expect( tokens[ 3 ].type ).toBeWithCase( "section_end" );
					expect( tokens[ 3 ].name ).toBeWithCase( "##items" );
				} );

				it( "scans set delimiter tags", function(){
					var tokens = variables.scanner.scan( "{{=<% %>=}}<%name%>" );

					expect( tokens ).toHaveLength( 2 );
					expect( tokens[ 1 ].type ).toBeWithCase( "set_delimiter" );
					expect( tokens[ 1 ].openDelimiter ).toBeWithCase( "{{" );
					expect( tokens[ 1 ].nextOpenDelimiter ).toBeWithCase( "<%" );
					expect( tokens[ 1 ].closeDelimiter ).toBeWithCase( "}}" );
					expect( tokens[ 1 ].nextCloseDelimiter ).toBeWithCase( "%>" );
					expect( tokens[ 2 ].type ).toBeWithCase( "variable" );
					expect( tokens[ 2 ].name ).toBeWithCase( "name" );
				} );

				it( "supports custom delimiters", function(){
					var tokens = variables.scanner.scan(
						template = "<%name%>",
						openDelimiter = "<%",
						closeDelimiter = "%>"
					);

					expect( tokens ).toHaveLength( 1 );
					expect( tokens[ 1 ].type ).toBeWithCase( "variable" );
					expect( tokens[ 1 ].name ).toBeWithCase( "name" );
				} );

				it( "handles standalone comment removing surrounding whitespace", function(){
					var template = "A#chr( 10 )#  {{! standalone }}#chr( 10 )#B";
					var tokens = variables.scanner.scan( template );

					expect( tokens ).toHaveLength( 3 );
					expect( tokens[ 1 ].type ).toBeWithCase( "text" );
					expect( tokens[ 1 ].value ).toBeWithCase( "A#chr( 10 )#" );
					expect( tokens[ 2 ].type ).toBeWithCase( "comment" );
					expect( tokens[ 3 ].type ).toBeWithCase( "text" );
					expect( tokens[ 3 ].value ).toBeWithCase( "B" );
				} );

				it( "assigns indent to standalone partial tags", function(){
					var template = "  {{> partial}}#chr( 10 )#";
					var tokens = variables.scanner.scan( template );

					var partialToken = {};
					for ( var t in tokens ) {
						if ( t.type == "partial" ) {
							partialToken = t;
							break;
						}
					}

					expect( partialToken ).toHaveKey( "indent" );
					expect( partialToken.indent ).toBeWithCase( "  " );
				} );

				it( "throws on unclosed tag", function(){
					expect( function(){
						variables.scanner.scan( "Hello {{name" );
					} ).toThrow( type = "Stubble.SyntaxException" );
				} );

				it( "throws on unclosed triple mustache", function(){
					expect( function(){
						variables.scanner.scan( "Hello {{{name}}" );
					} ).toThrow( type = "Stubble.SyntaxException" );
				} );

				it( "throws on invalid set delimiter tag", function(){
					expect( function(){
						variables.scanner.scan( "{{=bad=}}" );
					} ).toThrow( type = "Stubble.SyntaxException" );
				} );

				it( "scans multiple adjacent tags", function(){
					var tokens = variables.scanner.scan( "{{a}}{{b}}{{c}}" );

					expect( tokens ).toHaveLength( 3 );
					expect( tokens[ 1 ].name ).toBeWithCase( "a" );
					expect( tokens[ 2 ].name ).toBeWithCase( "b" );
					expect( tokens[ 3 ].name ).toBeWithCase( "c" );
				} );

				it( "keeps original spans and delimiters across standalone declarations", function(){
					var source = "  {{=<< }}=}}" & chr( 13 ) & chr( 10 ) & "<<##x}}A<<={{ }}=}}{{/x}}";
					var tags = variables.scanner.scan( source );
					expect( tags[ 1 ].startPos ).toBe( 3 );
					expect( tags[ 1 ].endPos ).toBe( 13 );
					expect( tags[ 2 ].startPos ).toBe( 16 );
					expect( tags[ 2 ].openDelimiter ).toBeWithCase( "<<" );
					expect( tags[ 2 ].closeDelimiter ).toBeWithCase( "}}" );
					expect( tags[ 4 ].openDelimiter ).toBeWithCase( "<<" );
					expect( tags[ 5 ].openDelimiter ).toBeWithCase( "{{" );
					expect( tags[ 5 ].endPos ).toBe( len( source ) );
				} );

				it( "preserves position information", function(){
					var tokens = variables.scanner.scan( "AB{{x}}CD" );

					expect( tokens[ 1 ].startPos ).toBe( 1 );
					expect( tokens[ 1 ].endPos ).toBe( 2 );
					expect( tokens[ 2 ].startPos ).toBe( 3 );
					expect( tokens[ 2 ].endPos ).toBe( 7 );
					expect( tokens[ 3 ].startPos ).toBe( 8 );
					expect( tokens[ 3 ].endPos ).toBe( 9 );
				} );
			} );
		} );
	}
}
