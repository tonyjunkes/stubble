component extends="testbox.system.BaseSpec" {
	function run(){
		describe( "Typed values in direct and compiled templates", function(){
			it( "distinguishes booleans from boolean-like text in repeated tags and sections", function(){
				var source = "{{##items}}{{.}}:{{##.}}T{{/.}}{{^.}}F{{/.}};{{/items}}";
				assertBoth( source, {
					items: [ false, true, 1 == 2, deserializeJSON( "true" ), javaCast( "boolean", false ), "FALSE", "no", "0", 0 ]
				}, "false:F;true:T;false:F;true:T;false:F;FALSE:T;no:T;0:T;0:F;" );
			} );

			it( "uses the supplied type for regular and inverted sections", function(){
				var source = "{{##v}}yes{{/v}}{{^v}}no{{/v}}";
				assertBoth( source, {}, "no" );
				assertBoth( source, { v: javaCast( "null", "" ) }, "no" );
				for ( var v in [ false, 0, 2 - 2, deserializeJSON( "0" ), javaCast( "long", 0 ), "", [] ] ) {
					assertBoth( source, { v: v }, "no" );
				}
				for ( var v in [ "no", "false", "0", " ", {}, true, -1, 1 / 2, deserializeJSON( "2" ), javaCast( "double", 3 ) ] ) {
					assertBoth( source, { v: v }, "yes" );
				}
			} );

			it( "escapes six characters only for ordinary tags and emits only supported scalars", function(){
				var source = "{{v}}|{{{v}}}|{{&v}}";
				assertBoth( source, {}, "||" );
				assertBoth( source, deserializeJSON( '{"v":null}' ), "||" );
				var raw = "&<>" & chr( 34 ) & "'/";
				assertBoth( source, { v: raw }, "&amp;&lt;&gt;&quot;&##x27;&##x2f;|" & raw & "|" & raw );
				for ( var v in [ { key: "secret" }, [ 1 ], queryNew( "id" ), createObject( "java", "java.lang.StringBuilder" ).init( "secret" ) ] ) {
					assertBoth( source, { v: v }, "||" );
				}
				assertBoth( "{{a}} {{b}} {{c}} {{d}} {{e}} {{f}}", {
					a: true, b: false, c: "001.00", d: -1.25, e: 0, f: "FALSE"
				}, "true false 001.00 -1.25 0 FALSE" );
			} );

			it( "formats timestamps to whole seconds while preserving date-like text and UUIDs", function(){
				var stamp = createDateTime( 2024, 12, 3, 9, 5, 36 );
				var offset = right( dateTimeFormat( stamp, "iso" ), 6 );
				if ( right( offset, 1 ) == "Z" || offset == "+00:00" ) {
					offset = "Z";
				}
				var id = "123e4567-e89b-12d3-a456-426614174000";
				assertBoth( "{{stamp}}|{{text}}|{{id}}", {
					stamp: dateAdd( "l", 123, stamp ),
					text: "12/03/2024 09:05",
					id: createObject( "java", "java.util.UUID" ).fromString( id )
				}, "2024-12-03T09:05:36" & offset & "|12&##x2f;03&##x2f;2024 09:05|" & id );
			} );

			it( "preserves distinct date-only and time-only types", function(){
				var clock = createTime( 9, 5, 36 );
				if ( isInstanceOf( clock, "lucee.runtime.type.dt.TimeImpl" ) ) {
					assertBoth( "{{v}}", { v: clock }, "09:05:36" );
				}
				assertBoth( "{{day}} {{clock}}", {
					day: createObject( "java", "java.time.LocalDate" ).parse( "2024-12-03" ),
					clock: createObject( "java", "java.time.LocalTime" ).parse( "09:05:00.123" )
				}, "2024-12-03 09:05:00" );
				assertBoth( "{{day}} {{clock}}", {
					day: createObject( "java", "java.sql.Date" ).valueOf( "2024-12-03" ),
					clock: createObject( "java", "java.sql.Time" ).valueOf( "09:05:36" )
				}, "2024-12-03 09:05:36" );
			} );

			if ( structKeyExists( server, "lucee" ) ) {
				it( "uses the active request zone for the same instant", function(){
					// BoxLang CFML can return an abbreviation like ET that setTimeZone rejects.
					var zone = getTimeZoneInfo().id;
					try {
						setTimeZone( "UTC" );
						var data = { v: createDateTime( 2024, 12, 3, 9, 5, 36 ) };
						assertBoth( "{{v}}", data, "2024-12-03T09:05:36Z" );
						setTimeZone( "Asia/Kolkata" );
						assertBoth( "{{v}}", data, "2024-12-03T14:35:36+05:30" );
					} finally {
						setTimeZone( zone );
					}
				} );
			}
		} );
	}

	private void function assertBoth( source, data, expected ){
		var renderer = new models.Stubble();
		expect( renderer.render( source, data ) ).toBeWithCase( expected );
		expect( renderer.compile( source ).render( data ) ).toBeWithCase( expected );
	}
}
