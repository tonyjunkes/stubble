component {
    property name="stubble" inject="Stubble@stubble";

    function index(event, rc, prc) {
        var identity = createObject("java", "java.util.IdentityHashMap").init();
        identity.put(variables.stubble, true);
        var descriptor = controller.getModuleService().getModuleConfigCache().stubble;
        var mappings = wirebox.getBinder().getMappings().keyArray().filter(function(name) {
            return name.listLast("@") == "stubble" && name contains "@";
        });
        prc.results = [
            getMetadata(descriptor).path,
            getMetadata(variables.stubble).path,
            identity.containsKey(wirebox.getInstance("Stubble@stubble")),
            variables.stubble.getCacheStats().maxEntries,
            controller.getSetting("modules").stubble.settings.maxExpansionDepth,
            mappings
        ];
        event.setView(view = "result", noLayout = true);
    }
}
