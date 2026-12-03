/// Minimal deterministic XML encoder / parser for FCPXML.
/// Web-safe: this library does not import the dart IO library.
library;

sealed class XmlNode {
  const XmlNode();
}

final class XmlText extends XmlNode {
  const XmlText(this.text);

  final String text;
}

final class XmlElement extends XmlNode {
  XmlElement(
    this.name, {
    Map<String, String>? attributes,
    List<XmlNode>? children,
  })  : attributes = Map.unmodifiable(attributes ?? const {}),
        children = List.unmodifiable(children ?? const []);

  final String name;
  final Map<String, String> attributes;
  final List<XmlNode> children;

  String? operator [](String attribute) => attributes[attribute];

  Iterable<XmlElement> get elements =>
      children.whereType<XmlElement>();

  XmlElement? childNamed(String childName) {
    for (final child in elements) {
      if (child.name == childName) {
        return child;
      }
    }
    return null;
  }

  List<XmlElement> childrenNamed(String childName) =>
      [for (final child in elements) if (child.name == childName) child];

  List<XmlElement> descendantsNamed(String childName) {
    final found = <XmlElement>[];
    void walk(XmlElement node) {
      for (final child in node.elements) {
        if (child.name == childName) {
          found.add(child);
        }
        walk(child);
      }
    }

    walk(this);
    return found;
  }

  String get text => [
        for (final child in children)
          if (child is XmlText)
            child.text
          else if (child is XmlElement)
            child.text,
      ].join();
}

/// Encode [root] as a complete XML document with a stable attribute order.
String encodeXmlDocument({
  required XmlElement root,
  String? doctype,
  List<String> preferredAttributes = const [],
}) {
  final buffer = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n');
  if (doctype != null) {
    buffer.writeln('<!DOCTYPE $doctype>');
  }
  _writeElement(buffer, root, 0, preferredAttributes);
  buffer.write('\n');
  return buffer.toString();
}

void _writeElement(
  StringBuffer buffer,
  XmlElement element,
  int depth,
  List<String> preferredAttributes,
) {
  buffer
    ..write('  ' * depth)
    ..write('<')
    ..write(element.name);
  final keys = _attributeOrder(element.attributes.keys, preferredAttributes);
  for (final key in keys) {
    buffer
      ..write(' ')
      ..write(key)
      ..write('="')
      ..write(escapeXml(element.attributes[key]!))
      ..write('"');
  }
  if (element.children.isEmpty) {
    buffer.write('/>');
    return;
  }
  final onlyText = element.children.length == 1 && element.children.first is XmlText;
  buffer.write('>');
  if (onlyText) {
    buffer
      ..write(escapeXml((element.children.first as XmlText).text))
      ..write('</')
      ..write(element.name)
      ..write('>');
    return;
  }
  buffer.write('\n');
  for (final child in element.children) {
    if (child is XmlText) {
      final trimmed = child.text.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      buffer
        ..write('  ' * (depth + 1))
        ..write(escapeXml(trimmed))
        ..write('\n');
    } else if (child is XmlElement) {
      _writeElement(buffer, child, depth + 1, preferredAttributes);
      buffer.write('\n');
    }
  }
  buffer
    ..write('  ' * depth)
    ..write('</')
    ..write(element.name)
    ..write('>');
}

List<String> _attributeOrder(
  Iterable<String> keys,
  List<String> preferred,
) {
  final remaining = keys.toSet();
  final ordered = <String>[];
  for (final key in preferred) {
    if (remaining.remove(key)) {
      ordered.add(key);
    }
  }
  final rest = remaining.toList()..sort();
  ordered.addAll(rest);
  return ordered;
}

String escapeXml(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

String unescapeXml(String value) {
  return value
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
}

/// Parse a well-formed XML document into an element tree.
XmlElement parseXmlDocument(String source) {
  final parser = _XmlParser(source);
  return parser.parseDocument();
}

final class _XmlParser {
  _XmlParser(this.source);

  final String source;
  int _pos = 0;

  XmlElement parseDocument() {
    _skipMisc();
    if (_startsWith('<?xml')) {
      _skipUntil('?>');
      _skipMisc();
    }
    if (_startsWith('<!DOCTYPE')) {
      _skipUntil('>');
      _skipMisc();
    }
    final root = _parseElement();
    _skipMisc();
    return root;
  }

  XmlElement _parseElement() {
    _expect('<');
    final name = _parseName();
    final attributes = <String, String>{};
    _skipSpaces();
    while (!_eof && !_startsWith('/>') && !_startsWith('>')) {
      final attr = _parseName();
      _skipSpaces();
      _expect('=');
      _skipSpaces();
      attributes[attr] = _parseQuoted();
      _skipSpaces();
    }
    if (_startsWith('/>')) {
      _pos += 2;
      return XmlElement(name, attributes: attributes);
    }
    _expect('>');
    final children = <XmlNode>[];
    while (!_eof) {
      if (_startsWith('</')) {
        break;
      }
      if (_startsWith('<!--')) {
        _skipUntil('-->');
        continue;
      }
      if (_startsWith('<')) {
        children.add(_parseElement());
      } else {
        final text = _parseText();
        if (text.isNotEmpty) {
          children.add(XmlText(text));
        }
      }
    }
    _expect('</');
    final closing = _parseName();
    if (closing != name) {
      throw FormatException('mismatched close tag </$closing> for <$name>');
    }
    _skipSpaces();
    _expect('>');
    return XmlElement(name, attributes: attributes, children: children);
  }

  String _parseName() {
    final start = _pos;
    while (_pos < source.length && _isNameChar(source.codeUnitAt(_pos))) {
      _pos++;
    }
    if (start == _pos) {
      throw FormatException('expected name at $_pos');
    }
    return source.substring(start, _pos);
  }

  String _parseQuoted() {
    if (_eof) {
      throw const FormatException('expected quoted attribute');
    }
    final quote = source[_pos];
    if (quote != '"' && quote != "'") {
      throw FormatException('expected quoted attribute at $_pos');
    }
    _pos++;
    final start = _pos;
    while (!_eof && source[_pos] != quote) {
      _pos++;
    }
    final raw = source.substring(start, _pos);
    _expect(quote);
    return unescapeXml(raw);
  }

  String _parseText() {
    final start = _pos;
    while (!_eof && source[_pos] != '<') {
      _pos++;
    }
    return unescapeXml(source.substring(start, _pos));
  }

  void _skipMisc() {
    while (!_eof) {
      _skipSpaces();
      if (_startsWith('<!--')) {
        _skipUntil('-->');
        continue;
      }
      break;
    }
  }

  void _skipSpaces() {
    while (!_eof && _isSpace(source.codeUnitAt(_pos))) {
      _pos++;
    }
  }

  void _skipUntil(String token) {
    final index = source.indexOf(token, _pos);
    if (index < 0) {
      throw FormatException('unclosed token $token at $_pos');
    }
    _pos = index + token.length;
  }

  void _expect(String token) {
    if (!_startsWith(token)) {
      throw FormatException('expected "$token" at $_pos');
    }
    _pos += token.length;
  }

  bool _startsWith(String token) => source.startsWith(token, _pos);

  bool get _eof => _pos >= source.length;

  static bool _isSpace(int unit) =>
      unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D;

  static bool _isNameChar(int unit) {
    final ch = String.fromCharCode(unit);
    return RegExp(r'[A-Za-z0-9:_.-]').hasMatch(ch);
  }
}
