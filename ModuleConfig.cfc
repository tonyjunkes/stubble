component {
    this.title = "stubble";
    this.author = "Tony Junkes";
    this.webURL = "https://github.com/tonyjunkes/stubble";
    this.description = "A Mustache-inspired template engine for CFML";
    this.version = "2.0.0";
    this.cfmapping = "stubble";
    this.autoMapModels = false;
    this.applicationHelper = ["helpers/StubbleHelper.cfm"];

    function configure() {
        settings = {
            cacheEnabled: true,
            cacheMaxEntries: 200,
            maxExpansionDepth: 64
        };
    }

    /**
     * Create the shared renderer after ColdBox applies application overrides. Injection and
     * the view helper resolve the same WireBox mapping.
     */
    function onLoad() {
        var renderer = new stubble.models.Stubble(
            cacheEnabled = settings.cacheEnabled,
            cacheMaxEntries = settings.cacheMaxEntries,
            maxExpansionDepth = settings.maxExpansionDepth
        );
        binder.map("Stubble@stubble", true).toValue(renderer);
    }

    /**
     * Clear the renderer cache and remove the mapping so a reload picks up fresh settings.
     */
    function onUnload() {
        if (binder.mappingExists("Stubble@stubble")) {
            wirebox.getInstance("Stubble@stubble").clearCache();
            binder.unMap("Stubble@stubble");
        }
    }
}
