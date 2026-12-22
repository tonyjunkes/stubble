component extends="testbox.system.BaseSpec" {
	private void function expectBoth( string template, struct data, struct partials, string expected ){
		var engine = new models.Stubble();
		expect( engine.render( template, data, partials ) ).toBeWithCase( expected );
		expect( engine.compile( template ).render( data, partials ) ).toBeWithCase( expected );
	}

	function run(){
		describe( "Block inheritance", function(){
			it( "preserves the opening line break of an inline default block", function(){
				for ( var eol in [ chr( 10 ), chr( 13 ), chr( 13 ) & chr( 10 ) ] ) {
					expectBoth( "A{{$x}}" & eol & "B{{/x}}C", {}, {}, "A" & eol & "BC" );
				}
			} );

			it( "keeps the outermost title through a chain and gives a nested card its own arguments", function(){
				var layouts = {
					page: "{{<base}}{{$title}}Page{{/title}}{{/base}}",
					base: "{{$title}}Base{{/title}}|{{$body}}{{/body}}|{{$title}}Base{{/title}}",
					card: "{{$title}}Default{{/title}}"
				};
				var template = "{{<page}}{{$title}}Site{{/title}}{{$body}}{{<card}}{{$title}}Card{{/title}}{{/card}}{{/body}}{{/page}}";
				expectBoth( template, {}, layouts, "Site|Card|Site" );
			} );

			it( "isolates a parent inside a reindented replacement", function(){
				var lf = chr( 10 );
				var layouts = {
					page: "  {{$body}}" & lf & "default" & lf & "  {{/body}}" & lf,
					card: "{{$title}}Default{{/title}}"
				};
				var template = "{{<page}}{{$title}}Site{{/title}}{{$body}}{{<card}}{{$title}}Card{{/title}}{{/card}}{{/body}}{{/page}}";
				expectBoth( template, {}, layouts, "  Card" & lf );
			} );

			it( "uses the defining delimiters for a multiline default block", function(){
				var lf = chr( 10 );
				var template = "{{=<% %>=}}<%$body%>" & lf & "  <%name%>" & lf & "<%/body%>";
				expectBoth( template, { name: "Ada" }, {}, "  Ada" & lf );
			} );

			it( "reindents source across delimiter changes and resolves values at the block location", function(){
				var lf = chr( 10 );
				var template = "{{=<% %>=}}<%<page%><%$body%>" & lf &
					"    <%name%>" & lf & "    <%=| |=%>" & lf & "    |detail|" & lf & "|/body||/page|";
				var page = "{{##item}}" & lf & "  {{$body}}" & lf & "default" & lf &
					"  {{/body}}" & lf & "{{/item}}" & lf & "YZ";
				var data = { name: "outer", item: { name: "Ada", detail: "a" & lf & "b" } };
				expectBoth( template, data, { page: page }, "  Ada" & lf & "  a" & lf & "b" & lf & "YZ" );
			} );

			it( "preserves data and layout line breaks and literal suffixes with or without replacement", function(){
				for ( var eol in [ chr( 10 ), chr( 13 ) & chr( 10 ), chr( 13 ) ] ) {
					var page = "{{$body}}" & eol & "{{value}}" & eol & "{{/body}}" & eol & "YZ" & eol;
					var data = { value: "A" & eol };
					for ( var body in [ "", "{{$body}}{{value}}{{/body}}" ] ) {
						var template = "{{<page}}" & eol & body & eol & "{{/page}}" & eol & "XY";
						expectBoth( template, data, { page: page }, "A" & eol & eol & "YZ" & eol & "XY" );
					}
				}
			} );

			it( "keeps exact block names and isolates callers of a cached layout after an error", function(){
				var engine = new models.Stubble();
				var page = "{{$title}}default{{/title}}|{{$Title}}other{{/Title}}";
				var first = engine.compile( "{{<page}}{{$title}}{{name}}{{>extra}}{{/title}}{{/page}}" );
				var second = engine.compile( "{{<page}}{{$Title}}second{{/Title}}{{/page}}" );
				expect( first.render( { name: "one" }, { page: page } ) ).toBeWithCase( "one|other" );
				expect( function(){
					first.render( { name: "bad" }, { page: page, extra: "{{##unclosed}}" } );
				} ).toThrow( type = "Stubble.SyntaxException" );
				expect( second.render( {}, { page: page } ) ).toBeWithCase( "default|second" );
				expect( first.render( { name: "new" }, { page: page } ) ).toBeWithCase( "new|other" );
			} );
		} );
	}
}
