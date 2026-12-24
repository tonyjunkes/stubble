component displayname="TemplateCache" {
	// Java strings preserve case. Access order makes each successful get an LRU update.
	variables._entries = createObject("java", "java.util.LinkedHashMap").init(
		javaCast("int", 16), javaCast("float", 0.75), javaCast("boolean", true)
	);
	variables._generation = 0;
	variables._pending = createObject("java", "java.util.HashMap").init();
	variables._cacheLockName = "Stubble.TemplateCache." & createUUID();
	variables._hits = 0;
	variables._misses = 0;
	variables._evictions = 0;

	public TemplateCache function init(boolean enabled = true, numeric maxEntries = 200) {
		variables._cacheEnabled = arguments.enabled;
		variables._cacheMaxEntries = arguments.maxEntries;
		return this;
	}

	/**
	 * Begin a new cache generation. Existing waiters still receive their result, but earlier
	 * compilations cannot repopulate the cleared cache.
	 */
	public void function clear() {
		lock name=variables._cacheLockName type="exclusive" timeout="5" {
			variables._generation++;
			variables._pending.clear();
			variables._entries.clear();
			variables._hits = 0;
			variables._misses = 0;
			variables._evictions = 0;
		}
	}

	public struct function getStats() {
		var stats = {};
		lock name=variables._cacheLockName type="readonly" timeout="5" {
			stats = {
				enabled: variables._cacheEnabled,
				maxEntries: variables._cacheMaxEntries,
				currentEntries: variables._entries.size(),
				hits: variables._hits,
				misses: variables._misses,
				evictions: variables._evictions
			};
		}
		return stats;
	}

	/**
	 * Reuse compiled nodes or compile outside the lock. Concurrent misses for the same key
	 * in one generation share a result or failure. A disabled cache calls the compiler
	 * directly.
	 *
	 * @template Exact source text, including case and whitespace.
	 * @openDelimiter Initial opening delimiter in the cache key.
	 * @closeDelimiter Initial closing delimiter in the cache key.
	 * @parseFn Callback receiving the source and both delimiters and returning compiled nodes.
	 */
	public array function getOrSet(
		required string template,
		required string openDelimiter,
		required string closeDelimiter,
		required function parseFn
	) {
		if (!variables._cacheEnabled) {
			return arguments.parseFn(arguments.template, arguments.openDelimiter, arguments.closeDelimiter);
		}

		// Length prefixes keep arbitrary delimiters and source unambiguous.
		var cacheKey = len(arguments.openDelimiter) & ":" & arguments.openDelimiter
			& len(arguments.closeDelimiter) & ":" & arguments.closeDelimiter & arguments.template;
		lock name=variables._cacheLockName type="exclusive" timeout="5" {
			if (variables._entries.containsKey(cacheKey)) {
				variables._hits++;
				return variables._entries.get(cacheKey);
			}
			variables._misses++;
			var pending = {};
			var owner = !variables._pending.containsKey(cacheKey);
			if (owner) {
				pending = {
					generation: variables._generation,
					ready: createObject("java", "java.util.concurrent.CountDownLatch").init(1)
				};
				variables._pending.put(cacheKey, pending);
			} else {
				pending = variables._pending.get(cacheKey);
			}
		}

		// Waiters consume the original outcome even if the entry is evicted or cleared.
		if (!owner) {
			pending.ready.await();
			if (structKeyExists(pending, "failure")) {
				throw(object = pending.failure);
			}
			return pending.nodes;
		}

		try {
			pending.nodes = arguments.parseFn(arguments.template, arguments.openDelimiter, arguments.closeDelimiter);
			lock name=variables._cacheLockName type="exclusive" timeout="5" {
				if (pending.generation == variables._generation) {
					variables._pending.remove(cacheKey);
					variables._entries.put(cacheKey, pending.nodes);
					if (variables._entries.size() > variables._cacheMaxEntries) {
						// BoxLang's keySet() does not preserve the map's access order.
						var oldest = variables._entries.entrySet().iterator().next().getKey();
						variables._entries.remove(oldest);
						variables._evictions++;
					}
				}
			}
			return pending.nodes;
		} catch (any failure) {
			pending.failure = failure;
			lock name=variables._cacheLockName type="exclusive" timeout="5" {
				if (pending.generation == variables._generation) {
					variables._pending.remove(cacheKey);
				}
			}
			rethrow;
		} finally {
			pending.ready.countDown();
		}
	}
}
