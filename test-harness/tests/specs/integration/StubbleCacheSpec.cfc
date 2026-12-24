/**
 * Stubble cache integration BDD Test
 */
component extends="testbox.system.BaseSpec" {
	function run( testResults, testBox ){
		describe( "Stubble cache controls integration", function(){
			beforeEach( function(){
				variables.stubble = new models.Stubble();
			} );

			it( "renders compiled syntax after clearing the cache without reloading the root", function(){
				var compiled = variables.stubble.compile( "Hello {{name}}" );
				variables.stubble.clearCache();
				expect( compiled.render( data = { name: "Ada" } ) ).toBeWithCase( "Hello Ada" );
				expect( variables.stubble.getCacheStats().currentEntries ).toBe( 0 );
			} );

			it( "keeps manually initialized settings independent of the default renderer", function(){
				var manual = createObject( "component", "models.Stubble" ).init(
					cacheEnabled = false, cacheMaxEntries = 3, maxExpansionDepth = 1
				);
				manual.render( "Hello" );
				variables.stubble.render( "Hello" );
				expect( manual.getCacheStats().enabled ).toBeFalse();
				expect( manual.getCacheStats().maxEntries ).toBe( 3 );
				expect( manual.getCacheStats().currentEntries ).toBe( 0 );
				expect( variables.stubble.getCacheStats().currentEntries ).toBe( 1 );
			} );

			it( "prevents reinitialization of a shared renderer", function(){
				expect( function(){ variables.stubble.init( cacheEnabled = false ); } )
					.toThrow( "Stubble.ConfigurationException" );
				expect( variables.stubble.getCacheStats().enabled ).toBeTrue();
			} );

			it( "reports default cache stats", function(){
				var stats = variables.stubble.getCacheStats();

				expect( stats ).toHaveKey( "enabled" );
				expect( stats ).toHaveKey( "maxEntries" );
				expect( stats ).toHaveKey( "currentEntries" );
				expect( stats.enabled ).toBeTrue();
				expect( stats.maxEntries ).toBe( 200 );
				expect( stats.currentEntries ).toBe( 0 );
			} );

			it( "rejects invalid options without coercion or rounding", function(){
				for ( var invalid in [ "true", "yes", 1, 0, {} ] ) {
					expect( function(){ new models.Stubble( cacheEnabled = invalid ); } )
						.toThrow( "Stubble.ConfigurationException" );
				}
				for ( var limit in [ 0, -1, 1.25, 1.5, "2", true, [] ] ) {
					expect( function(){ new models.Stubble( cacheMaxEntries = limit ); } )
						.toThrow( "Stubble.ConfigurationException" );
					expect( function(){ new models.Stubble( maxExpansionDepth = limit ); } )
						.toThrow( "Stubble.ConfigurationException" );
				}
			} );

			it( "caches parsed templates by template text", function(){
				variables.stubble.render( "Hello {{name}}", { name: "Ada" } );
				var firstStats = variables.stubble.getCacheStats();

				variables.stubble.render( "Hello {{name}}", { name: "Linus" } );
				var secondStats = variables.stubble.getCacheStats();

				expect( firstStats.currentEntries ).toBe( 1 );
				expect( secondStats.currentEntries ).toBe( 1 );
				expect( firstStats.misses ).toBe( 1 );
				expect( firstStats.hits ).toBe( 0 );
				expect( secondStats.hits ).toBe( 1 );
				expect( secondStats.misses ).toBe( 1 );
			} );

			it( "refreshes recency across entry points and keeps evicted compiled templates usable", function(){
				var renderer = new models.Stubble( cacheMaxEntries = 2 );
				renderer.render( "A" );
				var compiled = renderer.compile( "B {{name}}" );
				renderer.compile( "A" );
				renderer.render( "C" );
				expect( compiled.render( { name: "Ada" } ) ).toBeWithCase( "B Ada" );
				renderer.render( "A" );

				var stats = renderer.getCacheStats();
				expect( stats.currentEntries ).toBe( 2 );
				expect( stats.hits ).toBe( 2 );
				expect( stats.misses ).toBe( 3 );
				expect( stats.evictions ).toBe( 1 );
				renderer.render( "B {{name}}" );
				expect( renderer.getCacheStats().misses ).toBe( 4 );
			} );

			it( "shares syntax across roots, partials and parents while reevaluating providers", function(){
				var data = { name: "Ada" };
				var calls = 0;
				var partials = { card: function(){
					calls++;
					return "{{name}}";
				} };
				variables.stubble.compile( "{{name}}" );
				var page = variables.stubble.compile( "{{>card}}/{{<card}}{{/card}}" );
				expect( page.render( data, partials ) ).toBeWithCase( "Ada/Ada" );
				expect( page.render( { name: "Grace" }, partials ) ).toBeWithCase( "Grace/Grace" );
				expect( calls ).toBe( 4 );
				expect( data ).toBe( { name: "Ada" } );
				expect( isCustomFunction( partials.card ) ).toBeTrue();
				var stats = variables.stubble.getCacheStats();
				expect( stats.misses ).toBe( 2 );
				expect( stats.hits ).toBe( 4 );
			} );

			it( "counts each failed compilation without evicting valid syntax before recovery", function(){
				var renderer = new models.Stubble( cacheMaxEntries = 1 );
				var page = renderer.compile( "{{>card}}" );
				expect( function(){ renderer.compile( "{{##bad}}" ); } ).toThrow( "Stubble.SyntaxException" );
				expect( function(){ page.render( {}, { card: "{{##bad}}" } ); } ).toThrow( "Stubble.SyntaxException" );
				renderer.compile( "{{>card}}" );
				var stats = renderer.getCacheStats();
				expect( stats.misses ).toBe( 3 );
				expect( stats.hits ).toBe( 1 );
				expect( stats.evictions ).toBe( 0 );
				expect( page.render( {}, { card: "fixed" } ) ).toBeWithCase( "fixed" );
			} );

			it( "distinguishes each starting delimiter and skips plain lambda text", function(){
				var data = {
					name: "Ada",
					fn: function( body ){ return "<%name%>tail!>"; },
					plain: function(){ return "plain"; }
				};
				var first = variables.stubble.compile( "{{plain}}{{= < %> =}}<##fn%></fn%>" );
				var changedOpen = variables.stubble.compile( "{{= <% %> =}}<%##fn%><%/fn%>" );
				var changedClose = variables.stubble.compile( "{{= <% !> =}}<%##fn!><%/fn!>" );
				expect( first.render( data ) ).toBeWithCase( "plaintail!>" );
				expect( changedOpen.render( data ) ).toBeWithCase( "Adatail!>" );
				expect( changedClose.render( data ) ).toBeWithCase( "" );
				expect( variables.stubble.getCacheStats().misses ).toBe( 6 );
				changedOpen.render( data );
				expect( variables.stubble.getCacheStats().hits ).toBe( 1 );
			} );

			it( "preserves case and keeps enabled renderers independent", function(){
				var other = new models.Stubble();
				expect( variables.stubble.render( "Hello" ) ).toBeWithCase( "Hello" );
				expect( variables.stubble.render( "hello" ) ).toBeWithCase( "hello" );
				other.compile( "hello" );
				expect( variables.stubble.getCacheStats().misses ).toBe( 2 );
				variables.stubble.clearCache();
				expect( other.getCacheStats().misses ).toBe( 1 );
				expect( other.getCacheStats().currentEntries ).toBe( 1 );
			} );

			it( "can disable cache and avoid storing parsed templates", function(){
				variables.stubble = new models.Stubble( cacheEnabled = false );

				var disabledStats = variables.stubble.getCacheStats();
				expect( disabledStats.enabled ).toBeFalse();
				expect( disabledStats.currentEntries ).toBe( 0 );

				variables.stubble.render( "B {{name}}", { name: "Ada" } );
				var compiled = variables.stubble.compile( "{{>card}}" );
				expect( compiled.render( {}, { card: "hello" } ) ).toBeWithCase( "hello" );
				var afterRenderStats = variables.stubble.getCacheStats();
				expect( afterRenderStats.currentEntries ).toBe( 0 );
				expect( afterRenderStats.hits ).toBe( 0 );
				expect( afterRenderStats.misses ).toBe( 0 );
				expect( afterRenderStats.evictions ).toBe( 0 );
			} );

			it( "evicts least recently used templates when max entries is exceeded", function(){
				variables.stubble = new models.Stubble( cacheMaxEntries = 1 );

				variables.stubble.render( "One {{name}}", { name: "Ada" } );
				variables.stubble.render( "Two {{name}}", { name: "Ada" } );
				var stats = variables.stubble.getCacheStats();

				expect( stats.maxEntries ).toBe( 1 );
				expect( stats.currentEntries ).toBe( 1 );
			} );

			it( "resets entries and all counters without changing earlier snapshots", function(){
				var renderer = new models.Stubble( cacheMaxEntries = 1 );
				renderer.render( "A" );
				renderer.compile( "A" );
				renderer.render( "B" );
				var before = renderer.getCacheStats();
				renderer.clearCache();

				var stats = renderer.getCacheStats();
				expect( stats.currentEntries ).toBe( 0 );
				expect( stats.hits ).toBe( 0 );
				expect( stats.misses ).toBe( 0 );
				expect( stats.evictions ).toBe( 0 );
				expect( before.hits ).toBe( 1 );
				expect( before.misses ).toBe( 2 );
				expect( before.evictions ).toBe( 1 );
			} );
		} );
	}
}
