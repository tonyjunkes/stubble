component accessors="true" extends="tests.resources.AccessorLookupFixture" {
	property name="city";
	variables.city = "Paris";
	this.calls = 0;
	this.title = "field";
	this.greeting = function(){ return "Hello"; };
	this.signoff = () => "Bye";

	public string function getTitle() { return "wrong"; }
	public string function isRole() { return "wrong"; }
	public string function getRole() { return "admin"; }

	private string function getSecret() { return erase(); }
	package string function getInternal() { return erase(); }
	public string function getOptional( string input = "" ) { return erase(); }
	public string function getRequired( required string input ) { return erase(); }
	public string function onMissingMethod( required string missingMethodName, required struct missingMethodArguments ) {
		return erase();
	}

	public string function erase() {
		this.calls++;
		return "erased";
	}
}
