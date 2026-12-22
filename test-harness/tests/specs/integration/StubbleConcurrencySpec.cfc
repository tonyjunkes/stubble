/**
 * Stubble Integration Concurrency Test
 */
component extends="testbox.system.BaseSpec" {
	private void function expectCompleted( required any worker ){
		if ( arguments.worker.status == "TERMINATED" && structKeyExists( arguments.worker, "error" ) ) {
			fail( arguments.worker.error.message );
		}
		expect( arguments.worker.status ).toBe( "COMPLETED" );
	}

	/**
	 * Hold a cold compilation until every worker has joined it. Verify the workers share one
	 * outcome and an unrelated warm entry stays readable.
	 *
	 * @scenario Use success, failure or clear to select what happens before the workers resume.
	 */
	private void function checkOverlap( string scenario = "success" ){
		var cache = new models.TemplateCache( maxEntries = 1 );
		var renderer = new models.Renderer( cache );
		var attempts = createObject( "java", "java.util.concurrent.atomic.AtomicInteger" ).init( 0 );
		var release = createObject( "java", "java.util.concurrent.CountDownLatch" ).init( 1 );
		// Adobe copies CFC thread attributes. Request scope shares the actual instances.
		request.overlapCache = cache;
		var names = [];
		expect( renderer.render( "warm", {}, {} ) ).toBeWithCase( "warm" );
		try {
			for ( var i = 1; i <= 8; i++ ) {
				var worker = "cold_" & i & "_" & getTickCount();
				arrayAppend( names, worker );
				thread action="run" name=worker attempts=attempts release=release index=i scenario=scenario {
					var counter = attributes.attempts;
					var gate = attributes.release;
					var shouldFail = attributes.scenario == "failure";
					try {
						var nodes = request.overlapCache.getOrSet( "{{name}}", "{{", "}}", function( source, opener, closer ){
							counter.incrementAndGet();
							if ( !gate.await( 15, createObject( "java", "java.util.concurrent.TimeUnit" ).SECONDS ) ) {
								throw( message = "Compilation was never released" );
							}
							if ( shouldFail ) {
								throw( type = "Test.CompileFailure", message = "Controlled failure" );
							}
							return new models.Compiler().compile( source, opener, closer );
						} );
						thread.result = new models.Renderer( request.overlapCache ).renderCompiled( nodes, { name: "N" & attributes.index }, {} );
					} catch ( Test.CompileFailure e ) {
						thread.result = e.message;
					}
				}
			}
			// Every cold lookup must have joined before we allow compilation to finish.
			var deadline = getTickCount() + 8000;
			while ( ( cache.getStats().misses < 9 || !attempts.get() ) && getTickCount() < deadline ) {
				sleep( 10 );
			}
			expect( cache.getStats().misses ).toBe( 9 );
			expect( renderer.render( "warm", {}, {} ) ).toBeWithCase( "warm" );
			expect( cache.getStats().hits ).toBe( 1 );
			if ( scenario == "clear" ) {
				cache.clear();
				// The new generation can compile the same source before the old one finishes.
				expect( renderer.render( "{{name}}", { name: "fresh" }, {} ) ).toBeWithCase( "fresh" );
				expect( renderer.render( "fresh", {}, {} ) ).toBeWithCase( "fresh" );
			}
		} finally {
			release.countDown();
			thread action="join" name=arrayToList( names ) timeout=15000;
		}
		for ( var i = 1; i <= 8; i++ ) {
			expectCompleted( cfthread[ names[ i ] ] );
			expect( cfthread[ names[ i ] ].result ).toBeWithCase( scenario == "failure" ? "Controlled failure" : "N" & i );
		}
		expect( attempts.get() ).toBe( 1 );
		if ( scenario == "failure" ) {
			expect( renderer.render( "warm", {}, {} ) ).toBeWithCase( "warm" );
			expect( cache.getStats().hits ).toBe( 2 );
			expect( renderer.render( "{{name}}", { name: "retry" }, {} ) ).toBeWithCase( "retry" );
		}
		if ( scenario == "clear" ) {
			var stats = cache.getStats();
			expect( stats.evictions ).toBe( 1 );
			expect( stats.currentEntries ).toBe( 1 );
			expect( stats.hits ).toBe( 0 );
			expect( stats.misses ).toBe( 2 );
			expect( renderer.render( "{{name}}", { name: "new" }, {} ) ).toBeWithCase( "new" );
			expect( cache.getStats().misses ).toBe( 3 );
		}
	}

	function run( testResults, testBox ){
		describe( "Stubble Integration", function(){
			it( "shares one cold compilation across eight callers while unrelated hits proceed", function(){
				checkOverlap();
			} );

			it( "discards writes and statistics from compilations started before clear", function(){
				checkOverlap( "clear" );
			} );

			it( "releases all callers on failure, preserves warm entries and permits retry", function(){
				checkOverlap( "failure" );
			} );

			it( "isolates simultaneous contexts, partials and parent overrides on one compiled template", function(){
				request.sharedCompiled = new models.Stubble().compile(
					"{{##rows}}{{<layout}}{{$body}}{{.}}-{{>badge}}{{/body}}{{/layout}}{{/rows}}:{{title}}"
				);
				var names = [];
				var ready = createObject( "java", "java.util.concurrent.CountDownLatch" ).init( 2 );
				for ( var i = 1; i <= 2; i++ ) {
					var worker = "compiled_" & i & "_" & getTickCount();
					arrayAppend( names, worker );
					thread action="run" name=worker ready=ready index=i {
						var gate = attributes.ready;
						var id = attributes.index;
						thread.result = request.sharedCompiled.render(
							{ rows: [ "A" & id, "B" & id ], title: "T" & id },
							{
								layout: function(){
									gate.countDown();
									if ( !gate.await( 5, createObject( "java", "java.util.concurrent.TimeUnit" ).SECONDS ) ) {
										throw( message = "Renders did not overlap" );
									}
									return "[{{$body}}default{{/body}}]";
								},
								badge: "P" & id
							}
						);
					}
				}
				thread action="join" name=arrayToList( names ) timeout=15000;
				for ( var i = 1; i <= 2; i++ ) {
					var result = cfthread[ names[ i ] ];
					expectCompleted( result );
					expect( result.result ).toBeWithCase( "[A#i#-P#i#][B#i#-P#i#]:T#i#" );
				}
				expect( request.sharedCompiled.render() ).toBeWithCase( ":" );
			} );

			it( "handles concurrent renders on a shared instance and respects cache limits", function(){
				var threadNames  = [];
				var totalThreads = 20;
				var iterations   = 5;
				var maxEntries   = 7;

				request.sharedStubble = new models.Stubble( cacheMaxEntries = maxEntries );

				for ( var i = 1; i <= totalThreads; i++ ) {
					var threadName = "stubbleRender_" & i & "_" & getTickCount();
					arrayAppend( threadNames, threadName );

					thread
						action      = "run"
						name        = threadName
						threadIndex = i
						iterations  = iterations
					{
						thread.hadError = false;
						thread.completed = false;
						thread.result   = "";

						try {
							for ( var j = 1; j <= attributes.iterations; j++ ) {
								var template = "T" & attributes.threadIndex & "-" & j & ":{{name}}-{{##arr}}{{.}}{{/arr}}";
								thread.result = request.sharedStubble.render(
									template,
									{
										name : "N" & attributes.threadIndex,
										arr  : [ 1, 2, 3 ]
									}
								);
							}
						} catch ( any e ) {
							thread.hadError     = true;
							thread.errorMessage = e.message;
						} finally {
							thread.completed = true;
						}
					};
				}

				thread action = "join" name = arrayToList( threadNames ) timeout = 10000;

				for ( var i = 1; i <= arrayLen( threadNames ); i++ ) {
					var thisThreadName = threadNames[ i ];
					var expected       = "T" & i & "-" & iterations & ":N" & i & "-123";

					expect( structKeyExists( cfthread, thisThreadName ) ).toBeTrue();
					expect( structKeyExists( cfthread[ thisThreadName ], "completed" ) && cfthread[ thisThreadName ].completed )
						.toBeTrue( "Thread did not complete: #thisThreadName#" );
					expect( cfthread[ thisThreadName ].hadError )
						.toBeFalse( structKeyExists( cfthread[ thisThreadName ], "errorMessage" ) ? cfthread[ thisThreadName ].errorMessage : "" );
					expect( cfthread[ thisThreadName ].result ).toBeWithCase( expected );
				}

				var stats = request.sharedStubble.getCacheStats();
				expect( stats.enabled ).toBeTrue();
				expect( stats.maxEntries ).toBe( maxEntries );
				expect( stats.currentEntries ).toBe( maxEntries );
				expect( stats.hits ).toBe( 0 );
				expect( stats.misses ).toBe( totalThreads * iterations );
				expect( stats.evictions ).toBe( totalThreads * iterations - maxEntries );
			} );

			it( "remains stable when cache is cleared during concurrent renders", function(){
				var renderThreadNames  = [];
				var clearThreadNames  = [];
				var renderThreads      = 12;
				var renderIterations   = 12;
				var clearThreads      = 3;
				var clearIterations   = 20;

				request.sharedStubble = new models.Stubble( cacheMaxEntries = 6 );

				for ( var i = 1; i <= renderThreads; i++ ) {
					var renderThreadName = "stubbleRenderClear_" & i & "_" & getTickCount();
					arrayAppend( renderThreadNames, renderThreadName );

					thread
						action          = "run"
						name            = renderThreadName
						threadIndex     = i
						iterations      = renderIterations
					{
						thread.hadError = false;
						thread.completed = false;
						thread.result   = "";

						try {
							for ( var j = 1; j <= attributes.iterations; j++ ) {
								thread.result = request.sharedStubble.render(
									"{{##items}}{{name}}:{{.}};{{/items}}",
									{
										name  : "N" & attributes.threadIndex,
										items : [ 1, 2, 3 ]
									}
								);
							}
						} catch ( any e ) {
							thread.hadError     = true;
							thread.errorMessage = e.message;
						} finally {
							thread.completed = true;
						}
					};
				}

				for ( var i = 1; i <= clearThreads; i++ ) {
					var clearThreadName = "stubbleCacheClear_" & i & "_" & getTickCount();
					arrayAppend( clearThreadNames, clearThreadName );

					thread
						action        = "run"
						name          = clearThreadName
						iterations    = clearIterations
					{
						thread.hadError = false;
						thread.completed = false;
						thread.result   = "";

						try {
							for ( var j = 1; j <= attributes.iterations; j++ ) {
								request.sharedStubble.clearCache();
								thread.result = "ok";
							}
						} catch ( any e ) {
							thread.hadError     = true;
							thread.errorMessage = e.message;
						} finally {
							thread.completed = true;
						}
					};
				}

				thread action = "join" name = arrayToList( renderThreadNames ) timeout = 10000;
				thread action = "join" name = arrayToList( clearThreadNames ) timeout = 10000;

				for ( var i = 1; i <= arrayLen( renderThreadNames ); i++ ) {
					var thisRenderThreadName = renderThreadNames[ i ];
					var expected             = "N" & i & ":1;N" & i & ":2;N" & i & ":3;";

					expect( structKeyExists( cfthread, thisRenderThreadName ) ).toBeTrue();
					expect( structKeyExists( cfthread[ thisRenderThreadName ], "completed" ) && cfthread[ thisRenderThreadName ].completed )
						.toBeTrue( "Thread did not complete: #thisRenderThreadName#" );
					expect( cfthread[ thisRenderThreadName ].hadError )
						.toBeFalse( structKeyExists( cfthread[ thisRenderThreadName ], "errorMessage" ) ? cfthread[ thisRenderThreadName ].errorMessage : "" );
					expect( cfthread[ thisRenderThreadName ].result ).toBeWithCase( expected );
				}

				for ( var i = 1; i <= arrayLen( clearThreadNames ); i++ ) {
					var thisClearThreadName = clearThreadNames[ i ];

					expect( structKeyExists( cfthread, thisClearThreadName ) ).toBeTrue();
					expect( structKeyExists( cfthread[ thisClearThreadName ], "completed" ) && cfthread[ thisClearThreadName ].completed )
						.toBeTrue( "Thread did not complete: #thisClearThreadName#" );
					expect( cfthread[ thisClearThreadName ].hadError )
						.toBeFalse( structKeyExists( cfthread[ thisClearThreadName ], "errorMessage" ) ? cfthread[ thisClearThreadName ].errorMessage : "" );
					expect( cfthread[ thisClearThreadName ].result ).toBeWithCase( "ok" );
				}

				var stats = request.sharedStubble.getCacheStats();
				expect( stats.enabled ).toBeTrue();
				expect( stats.maxEntries ).toBe( 6 );
				expect( stats.currentEntries ).toBeLTE( stats.maxEntries );
			} );
		} );
	}
}
