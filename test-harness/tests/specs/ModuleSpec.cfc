component extends="coldbox.system.testing.BaseTestCase" appMapping="root" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll(){
		super.beforeAll();
	}

	function afterAll(){
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run(){
		describe( "Stubble ColdBox Module", function(){
			beforeEach( function( currentSpec ){
				setup();
			} );

			it( "applies module settings before sharing the renderer with the helper", function(){
				var renderer = getInstance( "Stubble@stubble" );
				expect( renderer.getCacheStats().maxEntries ).toBe( 7 );
				renderer.clearCache();
				var compiled = renderer.compile( "View helper rendered for {{name}}." );
				expect( compiled.render( data = { name: "Compiled" } ) ).toBeWithCase( "View helper rendered for Compiled." );
				expect( renderer.getCacheStats().currentEntries ).toBe( 1 );
				execute( event = "main.index", renderResults = true );
				// One handler template, three helper templates (one precompiled) and one partial.
				expect( renderer.getCacheStats().currentEntries ).toBe( 5 );
			} );

			it( "rejects each invalid setting before replacing the renderer on startup", function(){
				var moduleConfig = getController().getModuleService().getModuleConfigCache().stubble;
				var settings = getController().getSetting( "modules" ).stubble.settings;
				var renderer = getInstance( "Stubble@stubble" );
				var invalid = { cacheEnabled: "yes", cacheMaxEntries: 0, maxExpansionDepth: 0 };
				for ( var option in invalid ) {
					var original = settings[ option ];
					try {
						settings[ option ] = invalid[ option ];
						expect( function(){ moduleConfig.onLoad(); } ).toThrow( "Stubble.ConfigurationException", option );
						expect( getInstance( "Stubble@stubble" ) ).toBeSameInstanceAs( renderer );
					} finally {
						settings[ option ] = original;
					}
				}
			} );

			it( "renders controller and helper output through the harness app", function(){
				var event = execute( event = "main.index", renderResults = true );

				expect( event.getRenderedContent() )
					.toInclude( "Controller rendered for ColdBox." )
					.toInclude( "View helper rendered for ColdBox." );
			} );

			it( "renders positional helper arguments and empty defaults", function(){
				var event = execute( event = "main.index", renderResults = true );

				expect( event.getRenderedContent() )
					.toInclude( "Partial rendered for ColdBox." )
					.toInclude( "Empty defaults []" );
			} );

			it( "rejects view in the helper with or without data", function(){
				var renderer = getController().getRenderer();
				expect( function(){
					renderer.view( view = "main/legacy", args = { template: "Hello", view: {} } );
				} ).toThrow( "Stubble.ArgumentException", "view=.*data=" );

				expect( function(){
					renderer.view( view = "main/legacy", args = { template: "Hello", view: {}, data: {} } );
				} ).toThrow( "Stubble.ArgumentException", "view=.*data=" );
			} );

			it( "releases the singleton on unload and shares a fresh renderer after reload", function(){
				var modules = getController().getModuleService();
				var config = getController().getSetting( "coldboxConfig" );
				var overrides = config.getPropertyMixin( "moduleSettings", "variables" ).stubble;
				var original = duplicate( overrides );
				var first = getInstance( "Stubble@stubble" );
				first.render( "warm" );
				try {
					modules.unload( "stubble" );
					expect( getController().getWireBox().getBinder().mappingExists( "Stubble@stubble" ) ).toBeFalse();
					expect( first.getCacheStats().currentEntries ).toBe( 0 );

					overrides.cacheEnabled = false;
					overrides.cacheMaxEntries = 3;
					overrides.maxExpansionDepth = 2;
					config.loadStubble();
					expect( getController().getSetting( "modules" ).stubble.settings.maxExpansionDepth ).toBe( 2 );
					var fresh = getInstance( "Stubble@stubble" );
					expect( fresh ).notToBeSameInstanceAs( first );
					expect( fresh.getCacheStats().enabled ).toBeFalse();
					expect( fresh.getCacheStats().maxEntries ).toBe( 3 );
					expect( fresh.getCacheStats().currentEntries ).toBe( 0 );
					var event = execute( event = "main.index", renderResults = true );
					expect( event.getRenderedContent() ).toInclude( "View helper rendered for ColdBox." );
					expect( fresh.getCacheStats().currentEntries ).toBe( 0 );
					expect( first.getCacheStats().currentEntries ).toBe( 0 );
				} finally {
					structClear( overrides );
					structAppend( overrides, original );
					modules.unload( "stubble" );
					config.loadStubble();
				}
				var restored = getInstance( "Stubble@stubble" );
				expect( restored.getCacheStats().currentEntries ).toBe( 0 );
				execute( event = "main.index", renderResults = true );
				expect( restored.getCacheStats().currentEntries ).toBe( 5 );
			} );

			it( "registers only the public renderer as a module model", function(){
				var binder = getController().getWireBox().getBinder();
				expect( binder.mappingExists( "Stubble@stubble" ) ).toBeTrue();
				for ( var model in directoryList( expandPath( "/stubble/models" ), false, "name", "*.cfc" ) ) {
					var name = listFirst( model, "." );
					if ( name != "Stubble" ) {
						expect( binder.mappingExists( name & "@stubble" ) ).toBeFalse( name );
					}
				}
			} );

			it( "keeps standalone settings and cache independent of WireBox", function(){
				var renderer = getInstance( "Stubble@stubble" );
				renderer.clearCache();
				var standalone = new models.Stubble();
				expect( standalone.render( "{{name}}", { name: "Standalone" } ) ).toBeWithCase( "Standalone" );
				expect( standalone.getCacheStats().maxEntries ).toBe( 200 );
				expect( standalone.getCacheStats().currentEntries ).toBe( 1 );
				expect( renderer.getCacheStats().currentEntries ).toBe( 0 );
			} );
		} );
	}

}
