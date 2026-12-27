const SWIFT_KEYWORDS = new Set(['let', 'var', 'func', 'return', 'withAnimation']);
const SWIFT_TYPES = new Set(['Spring', 'CASpringAnimation']);
const JS_KEYWORDS = new Set(['const', 'let', 'var', 'type']);
const CSS_PROPS = new Set(['transition', '--spring']);

function pushToken(out, type, text) {
  if (!text) return;
  const prev = out[out.length - 1];
  if (prev && prev.type === type) {
    prev.text += text;
  } else {
    out.push({ type, text });
  }
}

function tokenizeCodeLine(line, format, state) {
  const tokens = [];
  if (format === 'aiSpec') {
    if (line.startsWith('#')) {
      pushToken(tokens, 'keyword', line);
      return tokens;
    }
    if (line.startsWith('- ')) {
      pushToken(tokens, 'punct', '- ');
      const rest = line.slice(2);
      const colonIdx = rest.indexOf(':');
      if (colonIdx > 0 && colonIdx < 16) {
        pushToken(tokens, 'prop', rest.slice(0, colonIdx + 1));
        pushToken(tokens, 'plain', rest.slice(colonIdx + 1));
      } else {
        tokenizeGeneric(rest, format, tokens);
      }
      return tokens;
    }
    pushToken(tokens, 'plain', line);
    return tokens;
  }

  // Handle continuing or opening block comments across lines (CSS, Swift, JS)
  if (state.inBlockComment) {
    const closeIdx = line.indexOf('*/');
    if (closeIdx >= 0) {
      pushToken(tokens, 'comment', line.slice(0, closeIdx + 2));
      state.inBlockComment = false;
      const rest = line.slice(closeIdx + 2);
      if (rest) {
        tokens.push(...tokenizeCodeLine(rest, format, state));
      }
      return tokens;
    }
    pushToken(tokens, 'comment', line);
    return tokens;
  }

  const trimmed = line.trimStart();
  if (trimmed.startsWith('//')) {
    pushToken(tokens, 'comment', line);
    return tokens;
  }

  const openIdx = line.indexOf('/*');
  if (openIdx >= 0) {
    if (openIdx > 0) {
      tokenizeGeneric(line.slice(0, openIdx), format, tokens);
    }
    const closeIdx = line.indexOf('*/', openIdx + 2);
    if (closeIdx >= 0) {
      pushToken(tokens, 'comment', line.slice(openIdx, closeIdx + 2));
      const rest = line.slice(closeIdx + 2);
      if (rest) {
        tokens.push(...tokenizeCodeLine(rest, format, state));
      }
    } else {
      pushToken(tokens, 'comment', line.slice(openIdx));
      state.inBlockComment = true;
    }
    return tokens;
  }

  // Handle trailing // comment on non-CSS lines
  if (format !== 'cssLinear') {
    const idx = line.indexOf('//');
    if (idx >= 0) {
      tokenizeGeneric(line.slice(0, idx), format, tokens);
      pushToken(tokens, 'comment', line.slice(idx));
      return tokens;
    }
  }

  tokenizeGeneric(line, format, tokens);
  return tokens;
}

function tokenizeGeneric(text, format, tokens) {
  const pattern =
    /("(?:\\.|[^"\\])*")|(\/\*[^*]*\*\/)|(\b(?:linear|transform|spring)\b(?=\s*\())|(--[a-zA-Z-]+)|(\.[a-zA-Z_][a-zA-Z0-9_]*)|(-?\d+(?:\.\d+)?%?)|([a-zA-Z_][a-zA-Z0-9_]*)|([{}()[\],;:=\.]+)|(\s+)/g;

  let lastIndex = 0;
  let match;
  while ((match = pattern.exec(text)) !== null) {
    if (match.index > lastIndex) {
      pushToken(tokens, 'plain', text.slice(lastIndex, match.index));
    }
    const [full, str, blockComment, fnName, cssVar, dotIdent, num, word, punct, ws] = match;
    if (str) {
      pushToken(tokens, 'string', str);
    } else if (blockComment) {
      pushToken(tokens, 'comment', blockComment);
    } else if (fnName) {
      pushToken(tokens, 'type', fnName);
    } else if (cssVar) {
      pushToken(tokens, 'prop', cssVar);
    } else if (dotIdent) {
      pushToken(tokens, 'prop', dotIdent);
    } else if (num) {
      pushToken(tokens, 'number', num);
    } else if (word) {
      if (format === 'cssLinear' && (CSS_PROPS.has(word) || word === 'ms')) {
        pushToken(tokens, word === 'ms' ? 'number' : 'prop', word);
      } else if (format === 'cssLinear' && word === 'motion') {
        pushToken(tokens, 'type', word);
      } else if ((format === 'swiftUI' || format === 'appKit') && SWIFT_KEYWORDS.has(word)) {
        pushToken(tokens, 'keyword', word);
      } else if ((format === 'swiftUI' || format === 'appKit') && SWIFT_TYPES.has(word)) {
        pushToken(tokens, 'type', word);
      } else if (format === 'framer' && JS_KEYWORDS.has(word)) {
        pushToken(tokens, word === 'type' ? 'prop' : 'keyword', word);
      } else if (
        (format === 'swiftUI' || format === 'framer') &&
        text.slice(match.index + full.length).startsWith(':')
      ) {
        pushToken(tokens, 'prop', word);
      } else {
        pushToken(tokens, 'plain', word);
      }
    } else if (punct) {
      pushToken(tokens, 'punct', punct);
    } else if (ws) {
      pushToken(tokens, 'plain', ws);
    }
    lastIndex = pattern.lastIndex;
  }
  if (lastIndex < text.length) {
    pushToken(tokens, 'plain', text.slice(lastIndex));
  }
}

export function tokenizeCode(code, format) {
  const lines = String(code ?? '').split('\n');
  const state = { inBlockComment: false };
  return lines.map((line) => tokenizeCodeLine(line, format, state));
}

/**
 * Safe DOM-based syntax highlighting renderer — strictly uses textContent (no innerHTML).
 */
export function renderHighlightedCode(container, code, format) {
  const frag = document.createDocumentFragment();
  const tokenizedLines = tokenizeCode(code, format);
  tokenizedLines.forEach((lineTokens, lineIdx) => {
    for (const tok of lineTokens) {
      if (tok.type === 'plain') {
        frag.appendChild(document.createTextNode(tok.text));
      } else {
        const span = document.createElement('span');
        span.className = `tok-${tok.type}`;
        span.textContent = tok.text;
        frag.appendChild(span);
      }
    }
    if (lineIdx < tokenizedLines.length - 1) {
      frag.appendChild(document.createTextNode('\n'));
    }
  });
  container.replaceChildren(frag);
}
