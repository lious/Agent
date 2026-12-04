part of 'caption_burnin.dart';

/// Compact, insertion-order JSON encoding used for hash and round-trip
/// comparisons. Key order is the responsibility of each `toJson`.
String captionCanonicalEncode(Object? value) => jsonEncode(value);

/// `sha256:` hex digest of the UTF-8 form of [captionCanonicalEncode].
String captionCanonicalHash(Object? value) =>
    'sha256:${_CaptionSha256.hashUtf8(captionCanonicalEncode(value))}';

double _finite(double value, String name) {
  if (value.isNaN || value.isInfinite) {
    throw CaptionBurninException(
      CaptionBurninCodes.invalidStructure,
      path: name,
      message: 'must be a finite number',
    );
  }
  return value == 0.0 ? 0.0 : value;
}

double _requireFinite(Object? json, String name) {
  if (json is! num || !json.isFinite) {
    throw CaptionBurninException(
      CaptionBurninCodes.invalidStructure,
      path: name,
      message: 'expected a finite number, got $json',
    );
  }
  return _finite(json.toDouble(), name);
}

int _requireInt(Object? json, String name) {
  if (json is int) return json;
  if (json is num && json.isFinite && json == json.roundToDouble()) {
    return json.toInt();
  }
  throw CaptionBurninException(
    CaptionBurninCodes.invalidStructure,
    path: name,
    message: 'expected an integer, got $json',
  );
}

String _requireString(Object? json, String name) {
  if (json is String) return json;
  throw CaptionBurninException(
    CaptionBurninCodes.invalidStructure,
    path: name,
    message: 'expected a string, got $json',
  );
}

bool _requireBool(Object? json, String name) {
  if (json is bool) return json;
  throw CaptionBurninException(
    CaptionBurninCodes.invalidStructure,
    path: name,
    message: 'expected a boolean, got $json',
  );
}

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String name) {
  if (value is Map) return _asStringKeyed(value);
  throw CaptionBurninException(
    CaptionBurninCodes.invalidStructure,
    path: name,
    message: 'expected an object, got $value',
  );
}

List<Object?> _requireList(Object? value, String name) {
  if (value is List) return List<Object?>.from(value);
  throw CaptionBurninException(
    CaptionBurninCodes.invalidStructure,
    path: name,
    message: 'expected a list, got $value',
  );
}

/// Web-safe SHA-256 (FIPS 180-4). 32-bit arithmetic only; no int64
/// literals and no `1 << 63` shifts.
final class _CaptionSha256 {
  _CaptionSha256._();

  static const _k = <int>[
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];

  static const _init = <int>[
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];

  static String hashUtf8(String input) => hashBytes(utf8.encode(input));

  static String hashBytes(List<int> bytes) {
    final padded = _pad(bytes);
    final state = List<int>.from(_init);
    final w = List<int>.filled(64, 0);
    for (var offset = 0; offset < padded.length; offset += 64) {
      for (var i = 0; i < 16; i++) {
        final j = offset + i * 4;
        w[i] =
            ((padded[j] << 24) |
                (padded[j + 1] << 16) |
                (padded[j + 2] << 8) |
                padded[j + 3]) &
            0xffffffff;
      }
      for (var i = 16; i < 64; i++) {
        final s0 =
            _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }
      var a = state[0];
      var b = state[1];
      var c = state[2];
      var d = state[3];
      var e = state[4];
      var f = state[5];
      var g = state[6];
      var h = state[7];
      for (var i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e) & g);
        final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;
        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }
      state[0] = (state[0] + a) & 0xffffffff;
      state[1] = (state[1] + b) & 0xffffffff;
      state[2] = (state[2] + c) & 0xffffffff;
      state[3] = (state[3] + d) & 0xffffffff;
      state[4] = (state[4] + e) & 0xffffffff;
      state[5] = (state[5] + f) & 0xffffffff;
      state[6] = (state[6] + g) & 0xffffffff;
      state[7] = (state[7] + h) & 0xffffffff;
    }
    final out = StringBuffer();
    for (final word in state) {
      out.write(word.toRadixString(16).padLeft(8, '0'));
    }
    return out.toString();
  }

  static int _rotr(int x, int n) {
    final v = x & 0xffffffff;
    return ((v >> n) | (v << (32 - n))) & 0xffffffff;
  }

  static Uint8List _pad(List<int> bytes) {
    final bitLen = bytes.length * 8;
    final withOne = bytes.length + 1;
    final padZero = (56 - (withOne % 64)) % 64;
    final out = Uint8List(withOne + padZero + 8);
    out.setRange(0, bytes.length, bytes);
    out[bytes.length] = 0x80;
    final total = out.length;
    var len = bitLen;
    for (var i = 0; i < 8; i++) {
      out[total - 1 - i] = len & 0xff;
      len >>= 8;
    }
    return out;
  }
}
