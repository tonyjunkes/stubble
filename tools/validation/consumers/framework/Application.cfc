component {
    this.name = hash(getCurrentTemplatePath());

    function onApplicationStart() {
        application.bootstrap = new coldbox.system.Bootstrap(
            "", getDirectoryFromPath(getCurrentTemplatePath())
        );
        application.bootstrap.loadColdbox();
        return true;
    }

    function onRequestStart(targetPage) {
        application.bootstrap.onRequestStart(arguments.targetPage);
        return true;
    }
}
