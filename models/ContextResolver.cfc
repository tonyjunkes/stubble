component displayname="ContextResolver" {
	/**
	 * Search outward for the first path segment, then follow the remaining segments only
	 * within that value. A retained null masks outer values. The result distinguishes a
	 * missing name from a blank value.
	 *
	 * @name Lookup path or a single dot for the current context.
	 * @contextStack Contexts ordered from the root to the innermost section.
	 * @nameParts Optional precomputed path segments from the compiler.
	 */
	public struct function lookup(
		required string name,
		required array contextStack,
		array nameParts = []
	) {
		var stack = arguments.contextStack;
		var stackCount = arrayLen(stack);

		if (arguments.name == ".") {
			return {
				found: stackCount > 0,
				value: stackCount > 0 ? stack[stackCount] : ""
			};
		}

		var parts = arguments.nameParts;
		if (arrayLen(parts) == 0) {
			parts = listToArray(arguments.name, ".");
		}

		var firstPart = arrayLen(parts) == 1 ? parts : [parts[1]];
		for (var i = stackCount; i >= 1; i--) {
			var resolved = _resolvePath(stack[i], firstPart);
			if (resolved.found) {
				if (arrayLen(parts) == 1) {
					return resolved;
				}
				return _resolvePath(resolved.value, arraySlice(parts, 2, arrayLen(parts) - 1));
			}
		}

		return { found: false, value: "" };
	}

	/**
	 * Follow a path within one context. A retained null at the final segment resolves to
	 * blank, while a null before the end stops traversal.
	 *
	 * @context Starting value for this lookup.
	 * @parts Ordered field names or one-based array indices.
	 */
	private struct function _resolvePath(required any context, required array parts) {
		var current = arguments.context;

		for (var i = 1; i <= arrayLen(arguments.parts); i++) {
			var key = arguments.parts[i];

			if (isStruct(current) && !isObject(current)) {
				if (structKeyExists(current, key)) {
					if (isNull(current[key])) {
						return { found: i == arrayLen(arguments.parts), value: "" };
					}
					current = current[key];
					continue;
				}
				if (_retainsNull(current, key)) {
					return { found: i == arrayLen(arguments.parts), value: "" };
				}
			}

			if (isArray(current)) {
				var size = arrayLen(current);
				if (len(key) > len(size) || !reFind("^[1-9][0-9]*$", key) || key > size) {
					return { found: false, value: "" };
				}
				if (!arrayIsDefined(current, key) || isNull(current[key])) {
					return { found: i == arrayLen(arguments.parts), value: "" };
				}
				current = current[key];
				continue;
			}

			var dynamicStep = _resolveDynamicPathStep(current, key);
			if (dynamicStep.found) {
				if (isNull(dynamicStep.value)) {
					return { found: i == arrayLen(arguments.parts), value: "" };
				}
				current = dynamicStep.value;
				continue;
			}

			return { found: false, value: "" };
		}

		return { found: true, value: current };
	}

	/**
	 * Check whether the engine preserved a null key that structKeyExists could not see. A
	 * missing key permits fallback to an outer context.
	 *
	 * @data Struct being searched.
	 * @key Field name to check using the case rules of the struct.
	 */
	private boolean function _retainsNull(required struct data, required string key) {
		// Lucee and BoxLang CFML expose retained nulls through the native map.
		// Never dispatch a containsKey function supplied by the template data.
		if (structKeyExists(server, "lucee") && !structKeyExists(arguments.data, "containsKey")) {
			return arguments.data.containsKey(arguments.key);
		}
		if (structKeyExists(server, "boxlang") && !structKeyExists(server, "lucee")) {
			return false;
		}
		// Adobe can retain a key in the enumeration while hiding it from both existence checks.
		var keys = structKeyArray(arguments.data);
		return !structKeyExists(server, "lucee") && structIsCaseSensitive(arguments.data)
			? arrayFind(keys, arguments.key) > 0
			: arrayFindNoCase(keys, arguments.key) > 0;
	}

	/**
	 * Read a public CFC field or a zero-argument getX or isX accessor, in that order.
	 * Explicit closures remain callable as lambdas. Unrelated methods stay hidden.
	 *
	 * @current Candidate object at the current path segment.
	 * @key Field name used to derive accessor names.
	 */
	private struct function _resolveDynamicPathStep(required any current, required string key) {
		var defaultResult = { found: false, value: "" };

		// Only CFCs expose structured component metadata. Never probe Java members.
		if (!isObject(arguments.current) || !isStruct(getMetadata(arguments.current))) {
			return defaultResult;
		}

		if (structKeyExists(arguments.current, arguments.key)) {
			if (isNull(arguments.current[arguments.key])) {
				return { found: true, value: "" };
			}
			var member = arguments.current[arguments.key];
			if (!isCustomFunction(member) || _isExplicitLambda(getMetadata(member))) {
				return { found: true, value: member };
			}
		}

		// Inspect the actual public function, including inherited and generated getters.
		for (var methodName in ["get" & arguments.key, "is" & arguments.key]) {
			if (!structKeyExists(arguments.current, methodName)) {
				continue;
			}
			var getter = arguments.current[methodName];
			if (!isCustomFunction(getter)) {
				continue;
			}
			var fn = getMetadata(getter);
			if (!_isExplicitLambda(fn) && fn.access == "public" && !arrayLen(fn.parameters)) {
				return { found: true, value: invoke(arguments.current, methodName, {}) };
			}
		}
		return defaultResult;
	}

	private boolean function _isExplicitLambda(required struct info) {
		// Lucee reports arrow functions as closures only in function metadata.
		return (structKeyExists(arguments.info, "closure") && arguments.info.closure)
			|| (structKeyExists(arguments.info, "lambda") && arguments.info.lambda);
	}
}
