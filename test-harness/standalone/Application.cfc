component {
    this.name = hash( getCurrentTemplatePath() );
    this.mappings[ "/models" ] = getDirectoryFromPath( getCurrentTemplatePath() ) & "../../models";
}
