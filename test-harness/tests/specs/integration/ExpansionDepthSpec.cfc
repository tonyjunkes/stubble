component extends="testbox.system.BaseSpec" {
	function run(){
		describe( "Active expansion depth", function(){
			it( "renders deep expansions without consuming the JVM call stack", function(){
				var engine = new models.Stubble( maxExpansionDepth = 256 );
				var partials = { leaf: "done" };
				for ( var i = 256; i >= 1; i-- ) {
					partials[ "p" & i ] = i == 256 ? "ok" : "{{>p" & (i + 1) & "}}";
				}
				var compiled = engine.compile( "{{>p1}}:{{>leaf}}" );
				expect( compiled.render( {}, partials ) ).toBeWithCase( "ok:done" );
				partials.p256 = "{{>leaf}}";
				expect( function(){ compiled.render( {}, partials ); } )
					.toThrow( type = "Stubble.ExpansionDepthException", regex = "for 'leaf' in 'p256'" );
			} );

			it( "reports the defining source of an override and an indented default block", function(){
				var engine = new models.Stubble( maxExpansionDepth = 1 );
				var partials = { p: "{{$b}}{{/b}}", q: "x", o: "one#chr(10)#two#chr(10)#  {{$b}}#chr(10)#    title#chr(13)##chr(10)#    {{>q}}#chr(10)#  {{/b}}#chr(10)#" };
				for ( var example in [
					{ source: "{{<p}}{{$b}}{{>q}}{{/b}}{{/p}}", location: "for 'q' at line 1, column 13" },
					{ source: "{{>o}}", location: "for 'q' in 'o' at line 5, column 5" }
				] ) {
					expect( function(){ engine.render( example.source, {}, partials ); } )
						.toThrow( type = "Stubble.ExpansionDepthException", regex = example.location );
					var compiled = engine.compile( example.source );
					expect( function(){ compiled.render( {}, partials ); } )
						.toThrow( type = "Stubble.ExpansionDepthException", regex = example.location );
				}
			} );

			it( "reports the original inclusion column when indented source shares a cache entry", function(){
				var engine = new models.Stubble( maxExpansionDepth = 1 );
				for ( var spaces in [ 2, 0, 1, 2 ] ) {
					var source = repeatString( " ", spaces ) & "{{>p}}";
					var partials = { p: repeatString( " ", 2 - spaces ) & "{{>q}}", q: "x" };
					var location = "for 'q' in 'p' at line 1, column " & ( 3 - spaces );
					expect( function(){ engine.render( source, {}, partials ); } )
						.toThrow( type = "Stubble.ExpansionDepthException", regex = location );
					var compiled = engine.compile( source );
					expect( function(){ compiled.render( {}, partials ); } )
						.toThrow( type = "Stubble.ExpansionDepthException", regex = location );
				}
			} );

			it( "rejects a nested partial before calling its provider and reports the inclusion site", function(){
				var renderer = new models.Stubble( maxExpansionDepth = 1 );
				var calls = { count: 0 };
				var partials = {
					outer: "first#chr(10)#x{{>inner}}",
					inner: function(){
						calls.count++;
						return "unexpected";
					}
				};
				try {
					renderer.render( "{{>outer}}", {}, partials );
					fail( "Expected the second expansion to be refused" );
				} catch ( Stubble.ExpansionDepthException e ) {
					expect( e.message ).toInclude( "outer" );
					expect( e.message ).toInclude( "inner" );
					expect( e.message ).toInclude( "line 2, column 2" );
				}
				expect( calls.count ).toBe( 0 );
			} );

			it( "shares the default 64 levels across partials, parents and both lambda kinds", function(){
				var compiled = new models.Stubble().compile( "{{>part}}" );
				var calls = { count: 0 };
				var partials = {
					part: function(){
						calls.count++;
						return calls.count > 64 ? "stop" : "{{<layout}}{{/layout}}";
					},
					layout: function(){
						calls.count++;
						return "{{value}}";
					}
				};
				var data = {
					value: function(){
						calls.count++;
						return "{{##wrap}}body{{/wrap}}";
					},
					wrap: function( body ){
						calls.count++;
						return "{{>part}}";
					}
				};
				expect( function(){ compiled.render( data, partials ); } ).toThrow( "Stubble.ExpansionDepthException" );
				expect( calls.count ).toBe( 64 );
				expect( compiled.render( {}, { part: "ok" } ) ).toBeWithCase( "ok" );
			} );

			it( "refuses parent providers and plain or section lambdas before invocation", function(){
				var compiled = new models.Stubble( maxExpansionDepth = 1 ).compile( "{{>outer}}" );
				var calls = { count: 0 };
				var excessive = function(){
					calls.count++;
					return "unexpected";
				};
				for ( var source in [ "{{<next}}{{/next}}", "{{next}}", "{{##next}}x{{/next}}", "{{>*next}}" ] ) {
					expect( function(){
						compiled.render( { next: excessive }, { outer: source, next: excessive } );
					} ).toThrow( "Stubble.ExpansionDepthException" );
				}
				expect( calls.count ).toBe( 0 );
			} );

			it( "preserves the parent depth through replacement blocks without charging for the block", function(){
				var source = "{{<layout}}{{$body}}{{>item}}{{/body}}{{/layout}}";
				var partials = { layout: "{{$body}}default{{/body}}", item: "ok" };
				expect( new models.Stubble( maxExpansionDepth = 2 ).render( source, {}, partials ) ).toBeWithCase( "ok" );
				expect( function(){
					new models.Stubble( maxExpansionDepth = 1 ).render( source, {}, partials );
				} ).toThrow( "Stubble.ExpansionDepthException" );
			} );

			it( "reuses the compiled root after a provider fails at the limit", function(){
				var compiled = new models.Stubble( maxExpansionDepth = 2 ).compile( "{{>outer}}" );
				var partials = {
					outer: "{{>inner}}",
					inner: function(){ throw( type = "App.ProviderFailure", message = "Unavailable" ); }
				};
				expect( function(){ compiled.render( {}, partials ); } ).toThrow( "App.ProviderFailure" );
				partials.inner = "ok";
				expect( compiled.render( {}, partials ) ).toBeWithCase( "ok" );
			} );

			it( "releases sibling expansions across ordinary sections and query rows", function(){
				var rows = queryNew( "label", "varchar", [ [ "a" ], [ "b" ] ] );
				var renderer = new models.Stubble( maxExpansionDepth = 1 );
				expect( renderer.render(
					"{{##groups}}{{##rows}}{{>cell}}{{suffix}}{{/rows}}{{/groups}}",
					{ groups: [ true, true ], rows: rows, suffix: function(){ return "!"; } },
					{ cell: "{{label}}" }
				) ).toBeWithCase( "a!b!a!b!" );
			} );

			it( "allows overlapping renders of the same compiled template to reach the limit independently", function(){
				var compiled = new models.Stubble( maxExpansionDepth = 2 ).compile( "{{>outer}}" );
				var ready = createObject( "java", "java.util.concurrent.CountDownLatch" ).init( 2 );
				var names = [];
				for ( var i = 1; i <= 2; i++ ) {
					var worker = "depth_" & i & "_" & getTickCount();
					arrayAppend( names, worker );
					thread action="run" name=worker compiled=compiled ready=ready {
						var gate = attributes.ready;
						thread.outputValue = attributes.compiled.render( {}, {
							outer: "{{>inner}}",
							inner: function(){
								gate.countDown();
								if ( !gate.await( 5, createObject( "java", "java.util.concurrent.TimeUnit" ).SECONDS ) ) {
									throw( message = "Renders did not overlap" );
								}
								return "ok";
							}
						} );
					}
				}
				thread action="join" name=arrayToList( names ) timeout=15000;
				for ( var workerName in names ) {
					expect( cfthread[ workerName ].outputValue ).toBeWithCase( "ok" );
				}
			} );
		} );
	}
}
