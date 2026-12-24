component {
	variables._contextResolver = new ContextResolver();
	// Lucee searches the filesystem for missing classes on every isInstanceOf call.
	variables._isAdobe = !isNull(server.coldfusion.productName) && server.coldfusion.productName == "ColdFusion Server";

	public Renderer function init(required any cache, numeric maxExpansionDepth = 64) {
		variables._maxExpansionDepth = arguments.maxExpansionDepth;
		variables._compiler = new Compiler();
		variables._cache = arguments.cache;
		return this;
	}

	public CompiledTemplate function compile(required string template) {
		return new CompiledTemplate(_compile(arguments.template), this);
	}

	public string function render(required string template, required any data, required struct partials) {
		return renderCompiled(_compile(arguments.template), arguments.data, arguments.partials);
	}

	/**
	 * Evaluate shared syntax with a new context stack, expansion depth and block overrides
	 * for each call.
	 *
	 * @nodes Read-only nodes for the compiled root.
	 * @data Initial lookup context.
	 * @partials Partial and parent sources or providers for this render.
	 */
	public string function renderCompiled(required array nodes, required any data, required struct partials) {
		return _renderNodes(arguments.nodes, {
			depth: 0,
			origin: { name: "", addedIndent: 0 },
			contextStack: [arguments.data],
			partials: arguments.partials,
			blockOverrides: {},
			inReplacement: false
		});
	}

	// --- Rendering ---

	/**
	 * Keep expansion depth on the traversal stack, independent of JVM stack size.
	 * Each frame owns its source and depth. Sections share their enclosing state.
	 *
	 * @nodes Compiled root nodes.
	 * @state Fresh state for this render, discarded on success or failure.
	 */
	private string function _renderNodes(required array nodes, required struct state) {
		var traversal = { frames: [{ nodes: arguments.nodes, nextNode: 1, state: arguments.state }], output: { chunks: [] } };
		while (arrayLen(traversal.frames)) {
			var frame = traversal.frames[arrayLen(traversal.frames)];
			var active = frame.state;
			if (frame.nextNode > arrayLen(frame.nodes)) {
				// Reuse one frame for every item in a list section.
				if (structKeyExists(frame, "items")) {
					arrayDeleteAt(active.contextStack, arrayLen(active.contextStack));
					if (frame.item < frame.itemCount) {
						frame.item = frame.item + 1;
						arrayAppend(active.contextStack, _sectionItem(frame));
						frame.nextNode = 1;
						continue;
					}
				}
				arrayDeleteAt(traversal.frames, arrayLen(traversal.frames));
				if (structKeyExists(frame, "outerOutput")) {
					var text = arrayToList(traversal.output.chunks, "");
					traversal.output = frame.outerOutput;
					if (structKeyExists(frame, "inclusion")) {
						_enterInclusion(frame.inclusion, frame.caller, traversal, text);
					} else if (structKeyExists(frame, "lineBreak")) {
						arrayAppend(traversal.output.chunks, len(text) ? text & frame.lineBreak : "");
					} else {
						arrayAppend(traversal.output.chunks, _escapeHtml(text));
					}
				}
				continue;
			}

			var node = frame.nodes[frame.nextNode];
			frame.nextNode = frame.nextNode + 1;
			switch (node.type) {
				case "text":
					arrayAppend(traversal.output.chunks, node.value);
					break;

				case "variable":
				case "unescaped":
					var lookup = variables._contextResolver.lookup(node.name, active.contextStack, node.nameParts);
					if (!lookup.found) {
						break;
					}

					var value = lookup.value;
					if (isCustomFunction(value)) {
						_enterLambda(value, node, active, traversal);
						break;
					}

					var renderedValue = _toString(value);
					if (node.type == "variable") {
						arrayAppend(traversal.output.chunks, _escapeHtml(renderedValue));
					} else {
						arrayAppend(traversal.output.chunks, renderedValue);
					}
					break;

				case "partial":
				case "parent":
					_enterInclusion(node, active, traversal);
					break;

				case "block":
					_enterBlock(node, active, traversal);
					break;

				case "section":
				case "inverted":
					_enterSection(node, active, traversal);
					break;

				default:
					throw(type = "Stubble.RendererException", message = "Unsupported node type: #node.type#");
			}
		}

		return arrayToList(traversal.output.chunks, "");
	}

	private void function _checkDepth(required struct node, required struct state, required string name) {
		if (arguments.state.depth >= variables._maxExpansionDepth) {
			throw(
				type = "Stubble.ExpansionDepthException",
				message = "Expansion limit #variables._maxExpansionDepth# exceeded for '#arguments.name#'#_expansionLocation(arguments.node, arguments.state.origin)#."
			);
		}
	}

	/**
	 * Trace a failing tag through reindented blocks to its defining template. The distance
	 * to the line ending stays constant when only the indentation changes.
	 *
	 * @node Tag that would exceed the expansion limit.
	 * @definition Origin chain linking each recompiled body to its defining block and source.
	 */
	private string function _expansionLocation(required struct node, required struct definition) {
		var source = arguments.node.source;
		var pos = arguments.node.startPos;
		var currentOrigin = arguments.definition;
		// Reindentation changes only line prefixes. On failure, map the tag
		// back by its distance from the end of the corresponding body line.
		while (structKeyExists(currentOrigin, "block")) {
			var body = Compiler::body(currentOrigin.block);
			var lineStart = 1;
			var boundary = reFind("\r\n|\r|\n", source, 1, true);
			while (boundary.pos[1] && boundary.pos[1] < pos) {
				var nextLine = boundary.pos[1] + boundary.len[1];
				lineStart = reFind("[\r\n]", body, lineStart) + boundary.len[1];
				boundary = reFind("\r\n|\r|\n", source, nextLine, true);
			}
			var bodyEnd = reFind("[\r\n]", body, lineStart);
			var tagEnd = reFind("[\r\n]", source, pos);
			pos = currentOrigin.block.openEndPos + (bodyEnd ? bodyEnd : len(body) + 1)
				- ((tagEnd ? tagEnd : len(source) + 1) - pos);
			source = currentOrigin.block.source;
			currentOrigin = currentOrigin.parent;
		}
		var location = Scanner::sourceLocation(source, pos - currentOrigin.addedIndent);
		var origin = len(currentOrigin.name) ? " in '#currentOrigin.name#'" : "";
		return origin & " at " & location;
	}

	/**
	 * Schedule the section body or append a section lambda result directly. Inverted
	 * sections keep the surrounding context. Lists reuse one frame across items.
	 *
	 * @node Ordinary or inverted section with its compiled children.
	 * @state Render state whose context stack receives the first item.
	 * @traversal Pending frames and output chunks to update.
	 */
	private void function _enterSection(
		required struct node,
		required struct state,
		required struct traversal
	) {
		var lookup = variables._contextResolver.lookup(
			arguments.node.name,
			arguments.state.contextStack,
			arguments.node.nameParts
		);
		var value = lookup.found ? lookup.value : "";
		var truthy = lookup.found && _isTruthy(value);

		if (arguments.node.type == "inverted") {
			if (!truthy) {
				arrayAppend(arguments.traversal.frames, { nodes: arguments.node.children, nextNode: 1, state: arguments.state });
			}
			return;
		}

		if (isCustomFunction(value)) {
			_enterLambda(value, arguments.node, arguments.state, arguments.traversal);
			return;
		}

		if (!truthy) {
			return;
		}

		var items = isQuery(value) || isArray(value) ? value : [value];
		var frame = {
			state: arguments.state,
			nodes: arguments.node.children,
			nextNode: 1,
			items: items,
			item: 1,
			itemCount: isQuery(items) ? queryRecordCount(items) : arrayLen(items)
		};
		arrayAppend(arguments.state.contextStack, _sectionItem(frame));
		arrayAppend(arguments.traversal.frames, frame);
	}

	/**
	 * Read the current item without moving a query cursor. Null array slots keep their place
	 * in the iteration and supply a blank context.
	 *
	 * @frame Section frame holding the collection and one-based item index.
	 */
	private any function _sectionItem(required struct frame) {
		if (!isQuery(arguments.frame.items)) {
			if (!arrayIsDefined(arguments.frame.items, arguments.frame.item) || isNull(arguments.frame.items[arguments.frame.item])) {
				return "";
			}
			return arguments.frame.items[arguments.frame.item];
		}

		// Read a single row by index without resolving metadata names as columns.
		return variables._isAdobe
			? queryGetRow(arguments.frame.items, arguments.frame.item)
			: queryRowData(arguments.frame.items, arguments.frame.item);
	}

	/**
	 * Resolve an inclusion once. A dynamic lambda can schedule a template whose
	 * rendered output supplies the name when traversal resumes here.
	 *
	 * @node Compiled inclusion tag.
	 * @state Caller state for lookup and depth checks.
	 * @traversal Frames and current output buffer.
	 * @resolvedName Name returned by a completed dynamic lambda, if any.
	 */
	private void function _enterInclusion(required struct node, required struct state, required struct traversal, string resolvedName) {
		var name = arguments.node.name;
		if (!isNull(arguments.resolvedName)) {
			name = arguments.resolvedName;
		} else if (structKeyExists(arguments.node, "dynamicName")) {
			var lookup = variables._contextResolver.lookup(arguments.node.dynamicName, arguments.state.contextStack, arguments.node.nameParts);
			if (!lookup.found || isNull(lookup.value)) {
				return;
			}
			if (isCustomFunction(lookup.value)) {
				_enterLambda(lookup.value, arguments.node, arguments.state, arguments.traversal);
				return;
			}
			name = _toString(lookup.value);
		}
		if (!len(name) || !structKeyExists(arguments.state.partials, name)) {
			return;
		}
		_checkDepth(arguments.node, arguments.state, name);
		var templateValue = arguments.state.partials[name];
		if (!isNull(local.templateValue) && isCustomFunction(templateValue)) {
			templateValue = templateValue();
		}
		if (isNull(local.templateValue) || !isInstanceOf(templateValue, "java.lang.String")) {
			throw(
				type = "Stubble.PartialException",
				message = "Partial or parent '#name#' requires a string or a provider returning a string."
			);
		}

		var inclusionState = arguments.state;
		if (arguments.node.type == "parent") {
			inclusionState = structCopy(arguments.state);
			inclusionState.blockOverrides = _collectBlockOverrides(arguments.node.children, arguments.state.origin);
			// Only parents along the inheritance chain receive the caller's overrides.
			if (!arguments.state.inReplacement && structCount(arguments.state.blockOverrides)) {
				structAppend(inclusionState.blockOverrides, arguments.state.blockOverrides, true);
			}
			inclusionState.inReplacement = false;
		}

		var indent = arguments.node.expansionIndent;
		arrayAppend(arguments.traversal.frames, _templateFrame(
			_indentSource(templateValue, indent), inclusionState, "{{", "}}", name, len(indent)
		));
	}

	/**
	 * Schedule a block with its defining source. A replacement hides its own
	 * override while retaining other overrides.
	 *
	 * @node Block at the expansion site.
	 * @state Current context and available block definitions.
	 * @traversal Pending frames and current output buffer.
	 */
	private void function _enterBlock(required struct node, required struct state, required struct traversal) {
		var overridden = structKeyExists(arguments.state.blockOverrides, arguments.node.blockKey);
		var sourceNode = overridden
			? arguments.state.blockOverrides[arguments.node.blockKey].node
			: arguments.node;
		var blockState = arguments.state;
		if (overridden) {
			// Nested blocks still see other overrides, even inside a replacement.
			var remaining = structCopy(arguments.state.blockOverrides);
			structDelete(remaining, arguments.node.blockKey);
			blockState = structCopy(arguments.state);
			blockState.origin = arguments.state.blockOverrides[arguments.node.blockKey].origin;
			blockState.blockOverrides = remaining;
			blockState.inReplacement = true;
		}

		if (!len(arguments.node.trailingLineBreak) && !sourceNode.recompile &&
			!len(sourceNode.definitionIndent) && !len(arguments.node.expansionIndent)) {
			arrayAppend(arguments.traversal.frames, { nodes: sourceNode.children, nextNode: 1, state: blockState });
			return;
		}

		var blockTemplate = Compiler::body(sourceNode);
		blockTemplate = _indentSource(blockTemplate, arguments.node.expansionIndent, sourceNode.definitionIndent);

		// Recompiling an indented block does not enter another expansion.
		var blockNodes = _compile(blockTemplate, sourceNode.renderOpenDelimiter, sourceNode.renderCloseDelimiter);
		var bodyState = structCopy(blockState);
		bodyState.origin = { block: sourceNode, parent: blockState.origin };
		var frame = { nodes: blockNodes, nextNode: 1, state: bodyState };
		if (len(arguments.node.trailingLineBreak) && !reFind("[\r\n]", right(blockTemplate, 1))) {
			frame.lineBreak = arguments.node.trailingLineBreak;
			frame.outerOutput = arguments.traversal.output;
			arguments.traversal.output = { chunks: [] };
		}
		arrayAppend(arguments.traversal.frames, frame);
	}

	/**
	 * Section lambdas receive the original body and use the opening delimiters.
	 * Interpolation and dynamic names use default delimiters. Capture nested output
	 * only when it needs escaping or must become an inclusion name.
	 *
	 * @lambdaFn Callable from the current context.
	 * @node Tag invoking the lambda.
	 * @state Enclosing context and expansion depth.
	 * @traversal Pending frames and current output buffer.
	 */
	private void function _enterLambda(required function lambdaFn, required struct node, required struct state, required struct traversal) {
		_checkDepth(arguments.node, arguments.state, arguments.node.name);
		var section = arguments.node.type == "section";
		var dynamic = structKeyExists(arguments.node, "dynamicName");
		var escape = arguments.node.type == "variable";
		var opener = section ? arguments.node.renderOpenDelimiter : "{{";
		var closer = section ? arguments.node.renderCloseDelimiter : "}}";
		var result = section ? arguments.lambdaFn(Compiler::body(arguments.node)) : arguments.lambdaFn();
		var text = isNull(local.result) ? "" : _toString(result);
		if (!find(opener, text)) {
			if (dynamic) {
				_enterInclusion(arguments.node, arguments.state, arguments.traversal, text);
			} else {
				arrayAppend(arguments.traversal.output.chunks, escape ? _escapeHtml(text) : text);
			}
			return;
		}

		var frame = _templateFrame(text, arguments.state, opener, closer, arguments.node.name);
		if (dynamic || escape) {
			frame.outerOutput = arguments.traversal.output;
			arguments.traversal.output = { chunks: [] };
			if (dynamic) {
				frame.inclusion = arguments.node;
				frame.caller = arguments.state;
			}
		}
		arrayAppend(arguments.traversal.frames, frame);
	}

	// --- Template Processing ---

	/**
	 * Compile nested source and advance depth only for this branch. Preserve the enclosing
	 * contexts and attribute syntax errors to the nested source.
	 *
	 * @template Partial, parent or lambda source to evaluate.
	 * @state Calling render state to copy for the expansion.
	 * @openDelimiter Initial opening delimiter for the nested template.
	 * @closeDelimiter Initial closing delimiter for the nested template.
	 * @sourceName Inclusion or lambda name for diagnostics.
	 * @addedIndent Characters added per line by the inclusion site.
	 */
	private struct function _templateFrame(
		required string template,
		required struct state,
		string openDelimiter = "{{",
		string closeDelimiter = "}}",
		string sourceName = "",
		numeric addedIndent = 0
	) {
		var nestedAst = [];
		try {
			nestedAst = _compile(arguments.template, arguments.openDelimiter, arguments.closeDelimiter, arguments.addedIndent);
		} catch (Stubble.SyntaxException error) {
			if (!len(arguments.sourceName)) {
				rethrow;
			}
			throw(type = "Stubble.SyntaxException", message = "In '#arguments.sourceName#': #error.message#");
		}
		var nestedState = structCopy(arguments.state);
		nestedState.depth = arguments.state.depth + 1;
		nestedState.origin = { name: arguments.sourceName, addedIndent: arguments.addedIndent };
		return { nodes: nestedAst, nextNode: 1, state: nestedState };
	}

	private array function _compile(
		required string template,
		string openDelimiter = "{{",
		string closeDelimiter = "}}",
		numeric addedIndent = 0
	) {
		var indent = arguments.addedIndent;
		var compiler = variables._compiler;

		return variables._cache.getOrSet(
			arguments.template,
			arguments.openDelimiter,
			arguments.closeDelimiter,
			function(required string template, required string openDelimiter, required string closeDelimiter) {
				return compiler.compile(template, openDelimiter, closeDelimiter, indent);
			}
		);
	}

	private struct function _collectBlockOverrides(required array nodes, required struct origin) {
		var overrides = {};

		for (var i = 1; i <= arrayLen(arguments.nodes); i++) {
			var node = arguments.nodes[i];
			if (node.type == "block") {
				overrides[node.blockKey] = { node: node, origin: arguments.origin };
			}
		}

		return overrides;
	}

	// --- Text Formatting ---

	/**
	 * Replace definition indentation before rendering so line breaks inside interpolated
	 * data do not acquire template indentation.
	 *
	 * @template Source whose original line endings must be preserved.
	 * @indentation Prefix to add to each source line.
	 * @removeIndent Common prefix to strip from matching nonblank lines.
	 */
	private string function _indentSource(required string template, required string indentation, string removeIndent = "") {
		if (!len(indentation) && !len(removeIndent)) {
			return template;
		}
		var chunks = [];
		var pos = 1;
		while (pos <= len(template)) {
			var boundary = reFind("\r\n|\r|\n", template, pos, true);
			var stop = boundary.pos[1] ? boundary.pos[1] : len(template) + 1;
			var line = mid(template, pos, stop - pos);
			if (len(removeIndent) && len(trim(line)) && left(line, len(removeIndent)) == removeIndent) {
				line = mid(line, len(removeIndent) + 1, len(line) - len(removeIndent));
			}
			arrayAppend(chunks, indentation & line & mid(template, stop, boundary.len[1]));
			pos = stop + boundary.len[1];
		}
		return arrayToList(chunks, "");
	}

	// --- Utility ---

	// Adobe uses CFBoolean for literals and java.lang.Boolean for computed values.
	private boolean function _isBooleanValue(required any value) {
		return isInstanceOf(arguments.value, "java.lang.Boolean")
			|| (variables._isAdobe && isInstanceOf(arguments.value, "coldfusion.runtime.CFBoolean"));
	}

	/**
	 * Apply section truthiness using runtime types. Numeric zero and empty collections are
	 * falsey, while every nonempty string is truthy, including the strings false and 0.
	 *
	 * @value Resolved section value before interpolation or escaping.
	 */
	private boolean function _isTruthy(any value = false) {
		if (isNull(arguments.value)) {
			return false;
		}
		if (_isBooleanValue(arguments.value)) {
			return arguments.value;
		}

		if (isQuery(arguments.value)) {
			return queryRecordCount(arguments.value) > 0;
		}
		if (isArray(arguments.value)) {
			return arrayLen(arguments.value) > 0;
		}

		if (isInstanceOf(arguments.value, "java.lang.Number")) {
			return arguments.value != 0;
		}

		return !isInstanceOf(arguments.value, "java.lang.String") || len(arguments.value) > 0;
	}

	private string function _escapeHtml(required string value) {
		var escaped = replace(arguments.value, "&", "&amp;", "all");
		escaped = replace(escaped, "<", "&lt;", "all");
		escaped = replace(escaped, ">", "&gt;", "all");
		escaped = replace(escaped, chr(34), "&quot;", "all");
		escaped = replace(escaped, chr(39), "&##x27;", "all");
		escaped = replace(escaped, "/", "&##x2f;", "all");

		return escaped;
	}

	private string function _toString(any value) {
		if (isNull(arguments.value)) {
			return "";
		}
		if (_isBooleanValue(arguments.value)) {
			return arguments.value ? "true" : "false";
		}
		if (isInstanceOf(arguments.value, "java.lang.String") || isInstanceOf(arguments.value, "java.lang.Number")) {
			return arguments.value & "";
		}
		if (isInstanceOf(arguments.value, "java.util.UUID")) {
			return arguments.value.toString();
		}
		if (isInstanceOf(arguments.value, "java.time.LocalDate") || isInstanceOf(arguments.value, "java.sql.Date")) {
			return arguments.value.toString();
		}
		if (isInstanceOf(arguments.value, "java.time.LocalTime")) {
			return createObject("java", "java.time.format.DateTimeFormatter").ofPattern("HH:mm:ss").format(arguments.value);
		}
		if (isInstanceOf(arguments.value, "java.sql.Time")) {
			return arguments.value.toString();
		}
		if (isDate(arguments.value)) {
			var stamp = dateTimeFormat(arguments.value, "iso");
			// Lucee retains distinct date/time classes for some constructors.
			if (isInstanceOf(arguments.value, "lucee.runtime.type.dt.TimeImpl")) {
				return mid(stamp, 12, 8);
			}
			if (isInstanceOf(arguments.value, "lucee.runtime.type.dt.DateImpl")) {
				return left(stamp, 10);
			}
			// BoxLang includes fractional seconds in ISO output.
			stamp = reReplace(stamp, "[.][0-9]+", "");
			return replace(stamp, "+00:00", "Z");
		}
		return "";
	}
}
