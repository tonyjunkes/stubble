component extends="testbox.system.BaseSpec" {
	private void function expectBoth( string source, struct data, string expected ){
		var engine = new models.Stubble();
		expect( engine.render( source, data ) ).toBeWithCase( expected );
		expect( engine.compile( source ).render( data ) ).toBeWithCase( expected );
	}

	function run( testResults, testBox ){
		describe( "Null values", function(){
			it( "keeps null getters from falling back to outer values", function(){
				expectBoth( "{{##bean}}{{nick}}|{{nick.name}}|{{unsetValue}}{{/bean}}",
					{ bean: new tests.resources.NullGetterFixture(), nick: "outer", unsetValue: "outer" }, "||" );
			} );

			it( "preserves null slots during list iteration", function(){
				expectBoth( "{{##a}}<{{.}}>{{/a}}", { a: deserializeJSON( "[1,null,2]" ) }, "<1><><2>" );
			} );

			it( "renders null interpolation and section lambda results as blank", function(){
				expectBoth( "{{l}}|{{##l}}x{{/l}}|{{>*l}}", { l: function(){ return javaCast( "null", "" ); } }, "||" );
				expectBoth( "{{l}}|{{##l}}x{{/l}}", { l: function(){} }, "|" );
			} );

			it( "never calls a data field to decide whether a missing key exists", function(){
				var inner = { containsKey: function(){ throw( message = "unexpected call" ); } };
				expectBoth( "{{##inner}}{{missing}}{{/inner}}", { inner: inner, missing: "outer" }, "outer" );
			} );

			it( "shadows outer fields only when the inner context retains a null key", function(){
				var inner = deserializeJSON( '{"jsonValue":null}' );
				inner.assigned = javaCast( "null", "" );
				var keys = structKeyArray( inner );
				var assigned = arrayFindNoCase( keys, "assigned" ) ? "" : "outer";
				var jsonValue = arrayFindNoCase( keys, "jsonValue" ) ? "" : "outer";
				expectBoth(
					"{{##inner}}{{assigned}}|{{jsonValue}}|{{missing}}{{/inner}}",
					{ inner: inner, assigned: "outer", jsonValue: "outer", missing: "outer" },
					assigned & "|" & jsonValue & "|outer"
				);
			} );

			it( "uses the requested null mode for assigned values", function(){
				var data = {};
				data.value = javaCast( "null", "" );
				var requested = createObject( "java", "java.lang.System" ).getEnv( "FULL_NULL" );
				var nativeBoxLang = structKeyExists( server, "boxlang" ) && !structKeyExists( server, "lucee" );
				var fullNull = nativeBoxLang || ( !isNull( requested ) && requested == "true" );
				expect( structKeyExists( data, "value" ) ).toBe( fullNull );
			} );

			it( "renders assigned and JSON nulls as blank interpolations", function(){
				var data = deserializeJSON( '{"value":null}' );
				data.assigned = javaCast( "null", "" );
				expectBoth( "{{assigned}}|{{value}}", data, "|" );
			} );

			it( "stops a dotted path at a null field or array slot", function(){
				var data = deserializeJSON( '{"user":{"profile":null},"items":[null,"next"]}' );
				expectBoth( "{{user.profile.name}}|{{items.1}}|{{items.1.name}}|{{items.2}}", data, "|||next" );
			} );
		} );
	}
}
