component displayname="Stubble" singleton {
	/**
	 * Configure this renderer once. Invalid settings or a second initialization raise
	 * Stubble.ConfigurationException.
	 *
	 * @cacheEnabled Enable automatic reuse of compiled syntax across renders.
	 * @cacheMaxEntries Maximum number of templates to retain in least-recently-used order.
	 * @maxExpansionDepth Maximum number of partials, parents and lambdas active at once.
	 */
	public Stubble function init(
		any cacheEnabled = true,
		any cacheMaxEntries = 200,
		any maxExpansionDepth = 64
	) {
		if (structKeyExists(variables, "_cache")) {
			throw(type = "Stubble.ConfigurationException", message = "Renderer settings are fixed at construction.");
		}
		var isAdobe = !isNull(server.coldfusion.productName) && server.coldfusion.productName == "ColdFusion Server";
		if (!isInstanceOf(arguments.cacheEnabled, "java.lang.Boolean")
			&& !(isAdobe && isInstanceOf(arguments.cacheEnabled, "coldfusion.runtime.CFBoolean"))) {
			throw(type = "Stubble.ConfigurationException", message = "cacheEnabled must be a boolean.");
		}
		for (var option in ["cacheMaxEntries", "maxExpansionDepth"]) {
			var value = arguments[option];
			// Adobe ColdFusion converts operands to integers before applying modulo.
			if (!isInstanceOf(value, "java.lang.Number") || value < 1 || value != fix(value)) {
				throw(type = "Stubble.ConfigurationException", message = option & " must be a positive whole number.");
			}
		}

		variables._cache = new TemplateCache(arguments.cacheEnabled, arguments.cacheMaxEntries);
		variables._renderer = new Renderer(variables._cache, arguments.maxExpansionDepth);

		return this;
	}

	/**
	 * Validate the root template and return a reusable CompiledTemplate. Stubble checks
	 * partials and lambda results only when a render reaches them.
	 *
	 * @template Mustache source text supplied by the caller.
	 */
	public CompiledTemplate function compile(required string template) {
		return variables._renderer.compile(arguments.template);
	}

	/**
	 * Render a template with fresh data and partials. Only compiled syntax can be reused
	 * between calls.
	 *
	 * @template Mustache source text loaded by the caller.
	 * @data Root context for name lookup and sections.
	 * @partials Named partial and parent sources or zero-argument providers returning source text.
	 */
	public string function render(required string template, any data = {}, struct partials = {}) {
		if (structKeyExists(arguments, "view")) {
			throw(
				type = "Stubble.ArgumentException",
				message = "The view= argument has been retired. Use data= instead."
			);
		}

		return variables._renderer.render(arguments.template, arguments.data, arguments.partials);
	}

	/**
	 * Discard cached syntax and reset statistics. Previously returned compiled templates
	 * remain usable.
	 */
	public void function clearCache() {
		variables._cache.clear();
	}

	/**
	 * Return a snapshot of cache settings, entry count, hits, misses and evictions since the
	 * last clear.
	 */
	public struct function getCacheStats() {
		return variables._cache.getStats();
	}
}
