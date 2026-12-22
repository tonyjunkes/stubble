component {
    property name="stubble" inject="Stubble@stubble";

    function index( event, rc, prc ) {
        prc.person = { name: "Ada & Co" };
        prc.greeting = variables.stubble.render( template = "Handler: {{name}}", data = prc.person );
        event.setView( view = "example", noLayout = true );
    }
}
