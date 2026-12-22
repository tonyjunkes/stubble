/**
 * TemplateCache BDD Test
 */
component extends="testbox.system.BaseSpec" {
	function run( testResults, testBox ){
		describe( "TemplateCache", function(){
			beforeEach( function(){
				variables.cache = new models.TemplateCache();
			} );

			describe( "getStats()", function(){
				it( "reports defaults on fresh instance", function(){
					var stats = variables.cache.getStats();

					expect( stats.enabled ).toBeTrue();
					expect( stats.maxEntries ).toBe( 200 );
					expect( stats.currentEntries ).toBe( 0 );
				} );
			} );

			describe( "clear()", function(){
				it( "removes all cached entries", function(){
					variables.cache.getOrSet( "a", "{{", "}}", function( t, o, c ){ return [ 1 ]; } );
					variables.cache.getOrSet( "b", "{{", "}}", function( t, o, c ){ return [ 2 ]; } );
					expect( variables.cache.getStats().currentEntries ).toBe( 2 );

					variables.cache.clear();
					expect( variables.cache.getStats().currentEntries ).toBe( 0 );
				} );
			} );

			describe( "getOrSet()", function(){
				it( "calls parseFn and caches the result", function(){
					var callCount = 0;
					var parseFn = function( t, o, c ){
						callCount++;
						return [ { type: "text", value: t } ];
					};

					var result1 = variables.cache.getOrSet( "hello", "{{", "}}", parseFn );
					var result2 = variables.cache.getOrSet( "hello", "{{", "}}", parseFn );

					expect( callCount ).toBe( 1 );
					expect( result1 ).toBe( result2 );
					expect( variables.cache.getStats().currentEntries ).toBe( 1 );
				} );

				it( "calls parseFn every time when cache is disabled", function(){
					variables.cache = new models.TemplateCache( enabled = false );
					var callCount = 0;
					var parseFn = function( t, o, c ){
						callCount++;
						return [];
					};

					variables.cache.getOrSet( "hello", "{{", "}}", parseFn );
					variables.cache.getOrSet( "hello", "{{", "}}", parseFn );

					expect( callCount ).toBe( 2 );
				} );

				it( "differentiates entries by template content", function(){
					var parseFn = function( t, o, c ){ return [ t ]; };

					variables.cache.getOrSet( "aaa", "{{", "}}", parseFn );
					variables.cache.getOrSet( "bbb", "{{", "}}", parseFn );

					expect( variables.cache.getStats().currentEntries ).toBe( 2 );
				} );

				it( "differentiates entries by delimiters", function(){
					var parseFn = function( t, o, c ){ return [ t ]; };

					variables.cache.getOrSet( "hello", "{{", "}}", parseFn );
					variables.cache.getOrSet( "hello", "<%", "%>", parseFn );

					expect( variables.cache.getStats().currentEntries ).toBe( 2 );
				} );

				it( "keeps delimiter boundaries exact even with embedded null characters", function(){
					var parseFn = function( t, o, c ){ return [ o ]; };
					variables.cache.getOrSet( "hello", "a", "b" & chr( 0 ) & "c", parseFn );
					var result = variables.cache.getOrSet( "hello", "a" & chr( 0 ) & "b", "c", parseFn );
					expect( result[ 1 ] ).toBe( "a" & chr( 0 ) & "b" );
				} );

				it( "returns the parseFn result", function(){
					var expected = [ { type: "text", value: "hi" } ];
					var result = variables.cache.getOrSet( "hi", "{{", "}}", function( t, o, c ){
						return expected;
					} );

					expect( result ).toBe( expected );
				} );
			} );

			describe( "LRU eviction", function(){
				it( "evicts the least recently used entry when maxEntries is exceeded", function(){
					variables.cache = new models.TemplateCache( enabled = true, maxEntries = 2 );
					var parseFn = function( t, o, c ){ return [ t ]; };

					variables.cache.getOrSet( "first", "{{", "}}", parseFn );
					variables.cache.getOrSet( "second", "{{", "}}", parseFn );
					variables.cache.getOrSet( "third", "{{", "}}", parseFn );

					expect( variables.cache.getStats().currentEntries ).toBe( 2 );
				} );

				it( "evicts in correct order with access pattern", function(){
					variables.cache = new models.TemplateCache( enabled = true, maxEntries = 2 );
					var callCount = 0;
					var parseFn = function( t, o, c ){
						callCount++;
						return [ t ];
					};

					// Insert first and second
					variables.cache.getOrSet( "first", "{{", "}}", parseFn );
					variables.cache.getOrSet( "second", "{{", "}}", parseFn );
					expect( callCount ).toBe( 2 );

					// Touch first (makes it most recently used)
					variables.cache.getOrSet( "first", "{{", "}}", parseFn );
					expect( callCount ).toBe( 2 ); // still cached

					// Insert third — should evict second (LRU), not first
					variables.cache.getOrSet( "third", "{{", "}}", parseFn );
					expect( callCount ).toBe( 3 );
					expect( variables.cache.getStats().currentEntries ).toBe( 2 );

					// First should still be cached
					variables.cache.getOrSet( "first", "{{", "}}", parseFn );
					expect( callCount ).toBe( 3 );

					// Second should have been evicted and needs re-parsing
					variables.cache.getOrSet( "second", "{{", "}}", parseFn );
					expect( callCount ).toBe( 4 );
				} );

				it( "tracks recent access before reaching capacity", function(){
					variables.cache = new models.TemplateCache( enabled = true, maxEntries = 3 );
					var callCount = 0;
					var parseFn = function( t, o, c ){
						callCount++;
						return [ t ];
					};

					variables.cache.getOrSet( "first", "{{", "}}", parseFn );
					variables.cache.getOrSet( "second", "{{", "}}", parseFn );
					variables.cache.getOrSet( "first", "{{", "}}", parseFn );
					variables.cache.getOrSet( "third", "{{", "}}", parseFn );
					variables.cache.getOrSet( "fourth", "{{", "}}", parseFn );

					// The pre-capacity access made first newer than second.
					variables.cache.getOrSet( "first", "{{", "}}", parseFn );
					expect( callCount ).toBe( 4 );

					variables.cache.getOrSet( "second", "{{", "}}", parseFn );
					expect( callCount ).toBe( 5 );
				} );
			} );
		} );
	}
}
