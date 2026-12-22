component displayname="Compiler" {
	variables.CONTAINER_NODE_TYPES = {
		section_start: "section",
		inverted_start: "inverted",
		block_start: "block",
		parent_start: "parent"
	};

	variables.scanner = new Scanner();

	/**
	 * Validate nesting and lookup paths, then return the root nodes. Source spans preserve
	 * the original text needed by section lambdas and block overrides.
	 *
	 * @template Source to compile, including any indentation applied by the caller.
	 * @openDelimiter Opening delimiter for the first tag.
	 * @closeDelimiter Closing delimiter for the first tag.
	 * @addedIndent Characters added to each line to discount when reporting syntax errors.
	 */
	public array function compile(
		required string template,
		required string openDelimiter,
		required string closeDelimiter,
		numeric addedIndent = 0
	) {
		var root = { type: "root", children: [] };
		var stack = [root];
		var inheritanceOwners = [];
		var localTokens = variables.scanner.scan(argumentCollection = arguments);

		for (var i = 1; i <= arrayLen(localTokens); i++) {
			var token = localTokens[i];
			var current = stack[arrayLen(stack)];

			if (!listFind("text,comment,set_delimiter", token.type)) {
				_validateName(template, token, addedIndent);
			}

			switch (token.type) {
				case "text":
					arrayAppend(current.children, token);
					break;

				case "variable":
				case "unescaped":
					arrayAppend(current.children, {
						type: token.type,
						source: template,
						startPos: token.startPos,
						endPos: token.endPos,
						name: token.name,
						nameParts: buildNameParts(token.name)
					});
					break;

				case "partial":
					var partial = {
						type: "partial",
						source: template,
						startPos: token.startPos,
						endPos: token.endPos,
						name: token.name,
						expansionIndent: structKeyExists(token, "indent") ? token.indent : ""
					};
					_prepareInclusion(partial, token);
					arrayAppend(current.children, partial);
					break;

				case "set_delimiter":
				case "comment":
					break;

				case "section_start":
				case "inverted_start":
				case "block_start":
				case "parent_start":
					var node = {
						type: variables.CONTAINER_NODE_TYPES[token.type],
						name: token.name,
						children: [],
						startPos: token.startPos,
						openEndPos: token.endPos,
						endPos: 0,
						source: template
					};

					if (token.type == "section_start" || token.type == "inverted_start") {
						node.nameParts = buildNameParts(token.name);
					}
					if (node.type == "parent") {
						_prepareInclusion(node, token);
					} else {
						node.renderOpenDelimiter = token.openDelimiter;
						node.renderCloseDelimiter = token.closeDelimiter;
					}

					if (listFind("block,parent", node.type) && structKeyExists(token, "indent")) {
						node.expansionIndent = token.indent;
						node.openEndPos = token.nextPos - 1;
					}

					if (node.type == "block") {
						// A leading delimiter directive and block can share a standalone line.
						if (i > 1 && localTokens[i - 1].type == "set_delimiter" &&
							Scanner::standaloneContext(template, localTokens[i - 1].startPos, token.endPos).isStandalone) {
							node.afterDirective = true;
						}
						// CFML structs fold case, so use an exact byte encoding as the override key.
						node.blockKey = binaryEncode(charsetDecode(node.name, "UTF-8"), "hex");
					}

					if ((node.type == "parent" || node.type == "block") && !structKeyExists(current, "hasInheritance")) {
						current.hasInheritance = true;
						arrayAppend(inheritanceOwners, current);
					}
					arrayAppend(current.children, node);
					arrayAppend(stack, node);
					break;

				case "section_end":
					if (arrayLen(stack) == 1) {
						Scanner::syntaxError(template, token.startPos - addedIndent, "Closing tag without opening tag '#token.name#'");
					}

					var openIndex = arrayLen(stack);
					if (compare(current.name, token.name) != 0 || left(token.name, 1) == chr(35)) {
						var opening = Scanner::sourceLocation(template, current.startPos - addedIndent);
						Scanner::syntaxError(template, token.startPos - addedIndent, "Opened '#current.name#' at #opening# but closed '#token.name#'");
					}

					current.closeStartPos = token.startPos;
					if (listFind("block,parent", current.type) && structKeyExists(token, "indent")) {
						current.closeStartPos -= len(token.indent);
						current.trailingLineBreak = token.lineBreak;
					}
					current.endPos = token.endPos;
					arrayDeleteAt(stack, openIndex);
					break;
			}
		}

		if (arrayLen(stack) != 1) {
			var unclosed = stack[arrayLen(stack)];
			Scanner::syntaxError(template, unclosed.startPos - addedIndent, "Unclosed section '#unclosed.name#'");
		}

		for (var owner in inheritanceOwners) {
			_finalizeInheritance(owner.children, template, owner.type == "parent");
			structDelete(owner, "hasInheritance");
		}

		return root.children;
	}

	/**
	 * Extract the body from the recorded source span without rendering its children. Block
	 * spans already account for standalone tag lines.
	 *
	 * @node Compiled section or block with opening and closing boundaries.
	 */
	public static string function body(required struct node) {
		var start = node.openEndPos + 1;
		return node.closeStartPos > start ? mid(node.source, start, node.closeStartPos - start) : "";
	}

	private void function _prepareInclusion(required struct node, required struct tag) {
		if (structKeyExists(tag, "dynamicName")) {
			node.dynamicName = tag.dynamicName;
			node.nameParts = buildNameParts(tag.dynamicName);
		}
	}

	/**
	 * Validate a lookup path or literal identifier. For dynamic inclusions, save the lookup
	 * path separately so closing tags still match the original name.
	 *
	 * @template Source used for error locations.
	 * @tag Scanner token to validate and annotate for dynamic lookup.
	 * @addedIndent Characters per line to subtract from diagnostic columns.
	 */
	private void function _validateName(required string template, required struct tag, required numeric addedIndent) {
		var path = tag.name;
		if (!len(path)) {
			Scanner::syntaxError(template, tag.startPos - addedIndent, "Empty tag name");
		}
		// Literal inclusion and block identifiers are names, not context lookups.
		if (listFind("partial,parent_start", tag.type) && left(path, 1) == "*") {
			path = trim(removeChars(path, 1, 1));
			tag.dynamicName = path;
		} else if (listFind("partial,parent_start,block_start,section_end", tag.type)) {
			return;
		}
		if (!len(path) || (path != "." && (left(path, 1) == "." || right(path, 1) == "." || find("..", path)))) {
			Scanner::syntaxError(template, tag.startPos - addedIndent, "Invalid path '#tag.name#'");
		}
	}

	private array function buildNameParts(required string name) {
		if (arguments.name == ".") {
			return ["."];
		}

		if (find(".", arguments.name) == 0) {
			return [arguments.name];
		}

		return listToArray(arguments.name, ".");
	}

	/**
	 * Normalize sibling nodes in place. Consume standalone whitespace only once and preserve
	 * separate indentation for a block definition and its expansion site.
	 *
	 * @nodes Sibling nodes that may include blocks, parents and adjacent text.
	 * @template Original source for body spans and standalone checks.
	 * @isParent True when the siblings are children of a parent tag and can define overrides.
	 */
	private void function _finalizeInheritance(required array nodes, required string template, required boolean isParent) {
		for (var i = 1; i <= arrayLen(arguments.nodes); i++) {
			var node = arguments.nodes[i];

			if (!listFindNoCase("block,parent", node.type)) {
				continue;
			}

			var raw = Compiler::body(node);
			var standaloneOpen = structKeyExists(node, "expansionIndent");
			var standaloneClose = structKeyExists(node, "trailingLineBreak");
			if (!standaloneClose) {
				node.trailingLineBreak = "";
			}

			// Only paired tags such as {{<page}}{{/page}} still have surrounding
			// whitespace in sibling text. Individual standalone lines were scanned away.
			if (!standaloneOpen) {
				node.expansionIndent = "";
				if (!standaloneClose && (!len(trim(raw)) || reFind("[\r\n]", raw))) {
					var pair = Scanner::standaloneContext(template, node.startPos, node.endPos);
					if (pair.isStandalone) {
						node.expansionIndent = pair.indentation;
						node.trailingLineBreak = pair.lineBreak;
						if (len(pair.indentation)) {
							var previous = nodes[i - 1];
							previous.value = mid(previous.value, 1, len(previous.value) - len(pair.indentation));
						}
						var consumed = pair.nextPos - node.endPos - 1;
						if (consumed && i < arrayLen(nodes) && nodes[i + 1].type == "text") {
							var following = nodes[i + 1];
							following.value = mid(following.value, consumed + 1, len(following.value) - consumed);
						}
					}
				}
			}

			if (node.type == "block") {
				// An override may start immediately after its parent's opening tag.
				var openingBreak = reFind("^[ \t]*(\r\n|\r|\n)", raw, 1, true);
				node.recompile = (arguments.isParent || structKeyExists(node, "afterDirective")) && !standaloneOpen && openingBreak.len[1] > 0;
				if (node.recompile) {
					node.openEndPos += openingBreak.len[1];
					raw = Compiler::body(node);
				}
				node.definitionIndent = reFind("[\r\n]", raw) ? _getCommonLeadingIndentation(raw) : "";
				if (!len(node.expansionIndent) && (standaloneOpen || node.recompile)) {
					node.expansionIndent = node.definitionIndent;
				}
			}
		}
	}

	/**
	 * Find the exact prefix of spaces and tabs shared by nonblank lines. Blank lines do not
	 * constrain the indentation removed from a block.
	 *
	 * @templateText Block body before applying the inclusion site indentation.
	 */
	private string function _getCommonLeadingIndentation(required string templateText) {
		var normalizedText = reReplace(arguments.templateText, chr(13) & chr(10) & "?", chr(10), "all");
		var lines = listToArray(normalizedText, chr(10), true);
		var commonIndent = "";
		var hasContent = false;

		for (var i = 1; i <= arrayLen(lines); i++) {
			var line = lines[i];
			if (!len(trim(line))) {
				continue;
			}

			var lineIndentMatch = reFind("^[ \t]*", line, 1, true);
			var lineIndent = lineIndentMatch.len[1] > 0 ? left(line, lineIndentMatch.len[1]) : "";

			if (!hasContent) {
				commonIndent = lineIndent;
				hasContent = true;
				continue;
			}

			commonIndent = _getCommonWhitespacePrefix(commonIndent, lineIndent);
			if (!len(commonIndent)) {
				break;
			}
		}

		return hasContent ? commonIndent : "";
	}

	private string function _getCommonWhitespacePrefix(required string firstIndent, required string secondIndent) {
		var maxLength = min(len(arguments.firstIndent), len(arguments.secondIndent));

		for (var i = 1; i <= maxLength; i++) {
			if (mid(arguments.firstIndent, i, 1) != mid(arguments.secondIndent, i, 1)) {
				return i > 1 ? left(arguments.firstIndent, i - 1) : "";
			}
		}

		return maxLength > 0 ? left(arguments.firstIndent, maxLength) : "";
	}
}
