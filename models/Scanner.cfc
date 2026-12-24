component displayname="Scanner" {
	/**
	 * Split source into ordered tokens while tracking delimiter changes and removing
	 * standalone lines. Token positions refer to the supplied source.
	 *
	 * @template Mustache source before standalone whitespace removal.
	 * @openDelimiter Opening delimiter in effect at the start of the source.
	 * @closeDelimiter Closing delimiter in effect at the start of the source.
	 * @addedIndent Number of indentation characters inserted per line to discount in diagnostics.
	 */
	public array function scan(
		required string template,
		string openDelimiter = "{{",
		string closeDelimiter = "}}",
		numeric addedIndent = 0
	) {
		var tokens = [];
		var pos = 1;
		var source = arguments.template;
		var opener = arguments.openDelimiter;
		var closer = arguments.closeDelimiter;
		if (!len(opener) || !len(closer)) {
			Scanner::syntaxError(source, 1, "Empty delimiter");
		}

		while (pos <= len(source)) {
			var start = find(opener, source, pos);
			if (!start) {
				arrayAppend(tokens, _textToken(source, pos, len(source)));
				break;
			}

			var token = _scanTag(source, start, opener, closer, addedIndent);
			var textEnd = start - 1;
			var nextPos = token.endPos + 1;
			if (_isStandaloneTokenType(token.type)) {
				var context = Scanner::standaloneContext(source, start, token.endPos);
				if (context.isStandalone) {
					textEnd = context.lineStart - 1;
					nextPos = context.nextPos;
					token.indent = context.indentation;
					token.nextPos = nextPos;
					token.lineBreak = context.lineBreak;
				}
			}

			if (textEnd >= pos) {
				arrayAppend(tokens, _textToken(source, pos, textEnd));
			}
			arrayAppend(tokens, token);
			if (token.type == "set_delimiter") {
				opener = token.nextOpenDelimiter;
				closer = token.nextCloseDelimiter;
			}
			pos = nextPos;
		}
		return tokens;
	}

	/**
	 * Read one tag, including its terminator. Delimiter declarations record the next pair on
	 * the token so the caller can switch after this tag.
	 *
	 * @source Complete source containing the tag.
	 * @start One-based position of the opening delimiter.
	 * @opener Current opening delimiter.
	 * @closer Current closing delimiter.
	 * @addedIndent Indentation added by the caller, in characters per line.
	 */
	private struct function _scanTag(
		required string source,
		required numeric start,
		required string opener,
		required string closer,
		required numeric addedIndent
	) {
		var bodyStart = start + len(opener);
		var triple = opener == "{{" && closer == "}}" && mid(source, bodyStart, 1) == "{";
		var terminator = triple ? "}}}" : closer;
		if (triple) {
			bodyStart++;
		}

		var first = _skipWhitespace(source, bodyStart);
		var declaration = !triple && mid(source, first, 1) == "=";
		var closePos = 0;
		if (declaration) {
			// Either new delimiter may contain the active closing delimiter.
			var marker = find("=", source, first + 1);
			if (!marker) {
				Scanner::syntaxError(source, start - addedIndent, "Unclosed set delimiter tag");
			}
			closePos = _skipWhitespace(source, marker + 1);
			if (compare(mid(source, closePos, len(closer)), closer) != 0) {
				Scanner::syntaxError(source, start - addedIndent, "Invalid set delimiter tag");
			}
		} else {
			closePos = find(terminator, source, bodyStart);
			if (!closePos) {
				Scanner::syntaxError(source, start - addedIndent, triple ? "Unclosed triple mustache tag" : "Unclosed tag");
			}
		}

		var content = trim(mid(source, bodyStart, closePos - bodyStart));
		var token = {
			type: triple ? "unescaped" : "variable",
			name: content,
			openDelimiter: opener,
			closeDelimiter: closer,
			startPos: start,
			endPos: closePos + len(terminator) - 1
		};
		if (declaration) {
			var pair = reMatch("\S+", mid(source, first + 1, marker - first - 1));
			if (arrayLen(pair) != 2) {
				Scanner::syntaxError(source, start - addedIndent, "Invalid set delimiter tag");
			}
			token.type = "set_delimiter";
			token.nextOpenDelimiter = pair[1];
			token.nextCloseDelimiter = pair[2];
		} else if (!triple && len(content)) {
			_classifyTag(token, content);
		}
		return token;
	}

	public static void function syntaxError(required string source, required numeric start, required string reason) {
		throw(type = "Stubble.SyntaxException", message = "#reason# at #Scanner::sourceLocation(source, start)#.");
	}

	private numeric function _skipWhitespace(required string template, required numeric pos) {
		while (arguments.pos <= len(arguments.template) && !len(trim(mid(arguments.template, arguments.pos, 1)))) {
			arguments.pos++;
		}
		return arguments.pos;
	}

	private struct function _textToken(required string template, required numeric startPos, required numeric endPos) {
		return {
			type: "text",
			value: mid(arguments.template, arguments.startPos, arguments.endPos - arguments.startPos + 1),
			startPos: arguments.startPos,
			endPos: arguments.endPos
		};
	}

	private void function _classifyTag(required struct token, required string content) {
		var sigil = left(arguments.content, 1);
		var body = trim(mid(arguments.content, 2, len(arguments.content) - 1));

		switch (sigil) {
			case "!":
				arguments.token.type = "comment";
				arguments.token.name = body;
				break;
			case ">":
				arguments.token.type = "partial";
				arguments.token.name = body;
				break;
			case "<":
				arguments.token.type = "parent_start";
				arguments.token.name = body;
				break;
			case "/":
				arguments.token.type = "section_end";
				arguments.token.name = body;

				break;
			case "##":
				arguments.token.type = "section_start";
				arguments.token.name = body;
				break;
			case "$":
				arguments.token.type = "block_start";
				arguments.token.name = body;
				break;
			case "^":
				arguments.token.type = "inverted_start";
				arguments.token.name = body;
				break;
			case "&":
				arguments.token.type = "unescaped";
				arguments.token.name = body;
				break;
			default:
				arguments.token.type = "variable";
				arguments.token.name = arguments.content;
		}
	}

	private boolean function _isStandaloneTokenType(required string tokenType) {
		return arrayFind(
			["comment", "partial", "block_start", "parent_start", "section_start", "section_end", "inverted_start", "set_delimiter"],
			arguments.tokenType
		);
	}

	/**
	 * Check whether a tag or paired inheritance construct occupies a line by itself. For a
	 * standalone span, return its indentation, original line break and next scan position.
	 *
	 * @source Complete template including surrounding whitespace.
	 * @start One-based position of the first opening delimiter.
	 * @endPos Inclusive position of the last closing delimiter character.
	 */
	public static struct function standaloneContext(required string source, required numeric start, required numeric endPos) {
		var lineStart = start;
		while (lineStart > 1 && !reFind("[^ \t]", mid(source, lineStart - 1, 1))) {
			lineStart--;
		}
		if (lineStart > 1 && !reFind("[\r\n]", mid(source, lineStart - 1, 1))) {
			return { isStandalone: false };
		}

		var nextPos = endPos == len(source) ? 0 : reFind("[^ \t]", source, endPos + 1);
		var lineBreak = "";
		if (!nextPos) {
			nextPos = len(source) + 1;
		} else if (reFind("[\r\n]", mid(source, nextPos, 1))) {
			lineBreak = mid(source, nextPos, mid(source, nextPos, 2) == chr(13) & chr(10) ? 2 : 1);
			nextPos += len(lineBreak);
		} else {
			return { isStandalone: false };
		}
		return {
			isStandalone: true,
			lineStart: lineStart,
			indentation: mid(source, lineStart, start - lineStart),
			lineBreak: lineBreak,
			nextPos: nextPos
		};
	}

	/**
	 * Format a one-based line and column for diagnostics. Count CRLF as one line break and
	 * accept lone CR and LF breaks.
	 *
	 * @source Template containing the reported position.
	 * @start One-based character offset in the source.
	 */
	public static string function sourceLocation(required string source, required numeric start) {
		var prefix = reReplace(mid(source, 1, start - 1), "\r\n?", chr(10), "all");
		var line = 1 + len(prefix) - len(replace(prefix, chr(10), "", "all"));
		var column = len(reReplace(prefix, "^[\s\S]*\n", "")) + 1;
		return "line #line#, column #column#";
	}
}
