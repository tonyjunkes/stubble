component extends="testbox.system.BaseSpec" {
	function run(){
		describe( "Compiled template behavior", function(){
			example( "empty source", "", "" );
			example( "literal text", "Hello World", "Hello World" );
			example( "simple name", "{{name}}", "Ada", { name: "Ada" } );
			example( "current context", "{{.}}", "Ada", "Ada" );
			example( "two part path", "{{user.name}}", "Ada", { user: { name: "Ada" } } );
			example( "nested path", "{{a.b.c}}", "C", { a: { b: { c: "C" } } } );
			example( "escaped and raw names", "{{user.name}} {{& html}}", "&lt;A&gt; <B>", { user: { name: "<A>" }, html: "<B>" } );
			example( "inline partial", "A{{> row}}B", "ARB", {}, { row: "R" } );
			example( "indented partial", "  {{> row}}", "  A" & chr( 10 ) & "  B", {}, { row: "A" & chr( 10 ) & "B" } );
			example( "comment between text runs", "A{{! ignore }}B", "AB" );
			example( "delimiter declaration", "{{=<% %>=}}hello", "hello" );
			example( "section children", "{{##people}}- {{name}}{{/people}}", "- Ada", { people: [ { name: "Ada" } ] } );
			example( "alternate section delimiters", "{{=<% %>=}}<%##wrap%>x<%/wrap%>", "A", {
				wrap: function( body ){ return "<%name%>"; }, name: "A"
			} );
			example( "inverted section", "{{^missing}}empty{{/missing}}", "empty" );
			example( "empty section", "a{{##on}}{{/on}}b", "ab", { on: true } );
			example( "nested sections", "{{##a}}{{##b}}{{.}}{{/b}}{{/a}}", "B", { a: { b: "B" } } );
			example( "default block", "{{$title}}Title{{/title}}", "Title" );
			example( "parent with override", "{{<page}}{{$title}}T{{/title}}{{/page}}", "[T]", {}, { page: "[{{$title}}X{{/title}}]" } );

			for ( var eol in [ chr( 10 ), chr( 13 ) & chr( 10 ), chr( 13 ) ] ) {
				var ending = binaryEncode( charsetDecode( eol, "UTF-8" ), "hex" );
				example( "block suffix after " & ending, "{{$b}}" & eol & "X" & eol & "{{/b}}" & eol & "YZ", "X" & eol & "YZ" );
				example( "parent suffix after " & ending, "{{<p}}" & eol & "{{/p}}" & eol & "Y", "XY", {}, { p: "X" } );
				var pad = chr( 9 ) & " ";
				var value = "A" & eol & "B" & eol;
				example( "data and layout newlines in an override " & ending,
					"{{<p}}{{$b}}{{value}}{{/b}}{{/p}}", pad & value & eol & "Y", { value: value },
					{ p: pad & "{{$b}}{{/b}}" & eol & "Y" } );
				example( "padded block lines through EOF " & ending,
					pad & "{{$b}}" & pad & eol & "X" & eol & pad & "{{/b}}" & pad, pad & "X" & eol );
				example( "padded parent and partial source " & ending,
					pad & "{{<p}}" & pad & eol & pad & "{{/p}}" & pad & eol & pad & "{{>p}}" & pad,
					pad & "X" & eol & pad & value & pad & "X" & eol & pad & value,
					{ value: value }, { p: "X" & eol & "{{value}}" } );
				example( "padded standalone directives and inline text " & ending,
					pad & "{{! comment}}" & pad & eol & pad & "{{##on}}" & pad & eol
					& pad & "{{value}}" & pad & eol & pad & "{{/on}}" & pad & eol
					& pad & "{{=<% %>=}}" & pad & eol & "X <%! inline %> Y" & eol & pad & "<%! end %>" & pad,
					pad & value & pad & eol & "X  Y" & eol, { on: true, value: value } );
			}

			it( "rejects a closing tag without an opener", function(){
				reject( "x{{/people}}", "line 1, column 2" );
			} );

			it( "identifies the innermost unclosed tag", function(){
				reject( "{{##a}}" & chr( 13 ) & "  {{^b}}", "line 2, column 3" );
			} );

			it( "requires exact section, inverted, block and parent names", function(){
				reject( "x{{##items}}{{/##items}}", "line 1, column 2" );
				for ( var opener in [ "##", "^", "$", "<" ] ) {
					reject( "{{" & opener & "Name}}{{/name}}", "line 1, column 10" );
					reject( "{{" & opener & "01}}{{/1}}", "line 1, column 8" );
				}
			} );
		} );
	}

	private void function example( title, source, expected, data = {}, partials = {} ){
		var sample = arguments;
		it( "renders " & title, function(){
			var engine = new models.Stubble( cacheEnabled = false );
			expect( engine.compile( sample.source ).render( sample.data, sample.partials ) ).toBeWithCase( sample.expected );
			expect( engine.render( sample.source, sample.data, sample.partials ) ).toBeWithCase( sample.expected );
		} );
	}

	private void function reject( source, location ){
		var engine = new models.Stubble();
		var template = arguments.source;
		expect( function(){ engine.compile( template ); } ).toThrow( type = "Stubble.SyntaxException", regex = location );
		expect( function(){ engine.render( template ); } ).toThrow( type = "Stubble.SyntaxException", regex = location );
	}
}
