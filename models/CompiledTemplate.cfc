component {
	/**
	 * Bind the compiled root to its renderer once, so later calls share the same settings
	 * and cache.
	 *
	 * @nodes Compiled nodes shared read-only across calls.
	 * @renderer Renderer responsible for evaluating the nodes and compiling nested templates.
	 */
	public CompiledTemplate function init(required array nodes, required any renderer) {
		if (structKeyExists(variables, "nodes")) {
			throw(type = "Stubble.ArgumentException", message = "A compiled template cannot be reinitialized.");
		}
		variables.nodes = arguments.nodes;
		variables.renderer = arguments.renderer;
		return this;
	}

	/**
	 * Render the compiled root with a fresh context stack. Concurrent calls can supply
	 * different data and partials without changing the compiled template.
	 *
	 * @data Root context for this call.
	 * @partials Named sources or zero-argument source providers for this call.
	 */
	public string function render(any data = {}, struct partials = {}) {
		if (structKeyExists(arguments, "view")) {
			throw(
				type = "Stubble.ArgumentException",
				message = "The view= argument has been retired. Use data= instead."
			);
		}
		return variables.renderer.renderCompiled(variables.nodes, arguments.data, arguments.partials);
	}
}
