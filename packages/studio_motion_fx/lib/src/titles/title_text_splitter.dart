/// Deterministic glyph / word tokenization for kinetic titles.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'title_json.dart';
import 'title_phase.dart';

/// One immutable token produced by [KineticTitleTextSplitter].
final class KineticTitleToken {
  /// Creates a token. [index] must be `>= 0`.
  factory KineticTitleToken({
    required int index,
    required String text,
    required bool isWhitespace,
  }) {
    if (index < 0) {
      throw ArgumentError.value(index, 'index', 'must be >= 0');
    }
    return KineticTitleToken._(
      index: index,
      text: text,
      isWhitespace: isWhitespace,
    );
  }

  const KineticTitleToken._({
    required this.index,
    required this.text,
    required this.isWhitespace,
  });

  /// Zero-based position in the token list.
  final int index;

  /// Token text. In glyph mode this is exactly one Unicode rune
  /// (possibly encoded as a surrogate pair). In word mode this is a
  /// complete word block.
  final String text;

  /// Whether this token is a whitespace placeholder. Only glyph mode
  /// emits whitespace tokens; word mode drops whitespace separators.
  final bool isWhitespace;

  /// Number of Unicode runes in [text].
  int get runeCount => text.runes.length;

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'index': index,
    'isWhitespace': isWhitespace,
    'text': text,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a token object.
  factory KineticTitleToken.fromJson(Object? json) {
    final map = requireObject(json, 'token');
    return KineticTitleToken(
      index: requireInt(requireField(map, 'index'), 'index'),
      text: requireString(requireField(map, 'text'), 'text'),
      isWhitespace: requireBool(
        requireField(map, 'isWhitespace'),
        'isWhitespace',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KineticTitleToken &&
      other.index == index &&
      other.text == text &&
      other.isWhitespace == isWhitespace;

  @override
  int get hashCode => Object.hash(index, text, isWhitespace);

  @override
  String toString() => 'KineticTitleToken($index, "$text", ws=$isWhitespace)';
}

/// Deterministic splitter for [TitleStaggerUnit.glyph] and
/// [TitleStaggerUnit.word].
final class KineticTitleTextSplitter {
  /// Stateless splitter.
  const KineticTitleTextSplitter();

  /// Tokenizes [text] according to [unit].
  ///
  /// * Glyph mode: one token per Unicode rune. Surrogate pairs (emoji
  ///   outside the BMP) stay as a single rune token. Whitespace runes
  ///   are preserved as placeholders with [KineticTitleToken.isWhitespace]
  ///   set to `true`.
  /// * Word mode: splits on whitespace and also at Latin / CJK / emoji
  ///   script boundaries so mixed runs such as `hello世界👍` become
  ///   `hello`, `世界`, `👍`. Consecutive non-whitespace characters of
  ///   the same script (including a CJK block) stay intact. Whitespace
  ///   is not emitted as a token.
  ///
  /// The empty string yields an empty list. The result is deterministic
  /// and does not depend on locale or clock state.
  List<KineticTitleToken> tokenize(String text, TitleStaggerUnit unit) {
    switch (unit) {
      case TitleStaggerUnit.glyph:
        return _tokenizeGlyphs(text);
      case TitleStaggerUnit.word:
        return _tokenizeWords(text);
    }
  }

  List<KineticTitleToken> _tokenizeGlyphs(String text) {
    final tokens = <KineticTitleToken>[];
    var index = 0;
    for (final rune in text.runes) {
      tokens.add(
        KineticTitleToken(
          index: index,
          text: String.fromCharCode(rune),
          isWhitespace: _isWhitespace(rune),
        ),
      );
      index += 1;
    }
    return unmodifiableList(tokens);
  }

  List<KineticTitleToken> _tokenizeWords(String text) {
    final tokens = <KineticTitleToken>[];
    final buffer = StringBuffer();
    _ScriptClass? current;

    void flush() {
      if (buffer.isEmpty) {
        current = null;
        return;
      }
      tokens.add(
        KineticTitleToken(
          index: tokens.length,
          text: buffer.toString(),
          isWhitespace: false,
        ),
      );
      buffer.clear();
      current = null;
    }

    for (final rune in text.runes) {
      final cls = _classify(rune);
      if (cls == _ScriptClass.whitespace) {
        flush();
        continue;
      }
      if (current == null) {
        current = cls == _ScriptClass.other ? _ScriptClass.latin : cls;
        buffer.writeCharCode(rune);
        continue;
      }
      if (cls == _ScriptClass.other) {
        // Attach punctuation / marks to the current word block.
        buffer.writeCharCode(rune);
        continue;
      }
      if (cls == current) {
        buffer.writeCharCode(rune);
        continue;
      }
      flush();
      current = cls;
      buffer.writeCharCode(rune);
    }
    flush();
    return unmodifiableList(tokens);
  }
}

enum _ScriptClass { whitespace, latin, cjk, emoji, other }

_ScriptClass _classify(int rune) {
  if (_isWhitespace(rune)) {
    return _ScriptClass.whitespace;
  }
  if (_isCjk(rune)) {
    return _ScriptClass.cjk;
  }
  if (_isEmoji(rune)) {
    return _ScriptClass.emoji;
  }
  if (_isLatinWordChar(rune)) {
    return _ScriptClass.latin;
  }
  return _ScriptClass.other;
}

bool _isWhitespace(int rune) {
  if (rune == 0x20 ||
      rune == 0x09 ||
      rune == 0x0A ||
      rune == 0x0D ||
      rune == 0x0B ||
      rune == 0x0C ||
      rune == 0xA0 ||
      rune == 0x1680 ||
      rune == 0x2028 ||
      rune == 0x2029 ||
      rune == 0x202F ||
      rune == 0x205F ||
      rune == 0x3000 ||
      rune == 0xFEFF) {
    return true;
  }
  return rune >= 0x2000 && rune <= 0x200A;
}

bool _isCjk(int rune) {
  return (rune >= 0x3400 && rune <= 0x4DBF) ||
      (rune >= 0x4E00 && rune <= 0x9FFF) ||
      (rune >= 0xF900 && rune <= 0xFAFF) ||
      (rune >= 0x20000 && rune <= 0x2FAFF) ||
      (rune >= 0x3040 && rune <= 0x30FF) ||
      (rune >= 0x31F0 && rune <= 0x31FF) ||
      (rune >= 0xAC00 && rune <= 0xD7AF) ||
      (rune >= 0x1100 && rune <= 0x11FF) ||
      (rune >= 0x3130 && rune <= 0x318F) ||
      (rune >= 0xFF00 && rune <= 0xFFEF) ||
      (rune >= 0x3001 && rune <= 0x303F);
}

bool _isLatinWordChar(int rune) {
  if (rune >= 0x30 && rune <= 0x39) {
    return true;
  }
  if (rune >= 0x41 && rune <= 0x5A) {
    return true;
  }
  if (rune >= 0x61 && rune <= 0x7A) {
    return true;
  }
  // Latin-1 / Extended letters commonly used in European names.
  if (rune >= 0xC0 && rune <= 0x24F && rune != 0xD7 && rune != 0xF7) {
    return true;
  }
  return rune == 0x27 || rune == 0x2D || rune == 0x2019 || rune == 0x5F;
}

bool _isEmoji(int rune) {
  if (rune == 0x200D ||
      rune == 0xFE0E ||
      rune == 0xFE0F ||
      rune == 0x20E3 ||
      (rune >= 0x1F1E6 && rune <= 0x1F1FF) ||
      (rune >= 0x1F3FB && rune <= 0x1F3FF)) {
    return true;
  }
  return (rune >= 0x1F000 && rune <= 0x1FAFF) ||
      (rune >= 0x1F300 && rune <= 0x1F5FF) ||
      (rune >= 0x1F600 && rune <= 0x1F64F) ||
      (rune >= 0x1F680 && rune <= 0x1F6FF) ||
      (rune >= 0x1F900 && rune <= 0x1F9FF) ||
      (rune >= 0x2600 && rune <= 0x27BF) ||
      (rune >= 0x2300 && rune <= 0x23FF) ||
      rune == 0x00A9 ||
      rune == 0x00AE ||
      rune == 0x2122;
}
