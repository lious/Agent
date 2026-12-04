/// Pure-Dart SHA-256 for canonical plan hashes.
///
/// Implemented with 32-bit wrapping arithmetic only (no `1 << 63`
/// and no int64 maximum literals) so the digest stays exact on
/// dart2js. Web-safe: no `dart:io`.
library;

import 'dart:convert';

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';

/// Canonical plan / model hash: `sha256:` plus 64 lowercase hex
/// characters of the lexicographic canonical JSON.
String broadcastLegalizeCanonicalHash(Map<String, dynamic> json) =>
    'sha256:${sha256Hex(utf8.encode(encodeCanonicalJson(json)))}';

/// SHA-256 digest of [message] as 64 lowercase hex characters.
String sha256Hex(List<int> message) {
  final h = _sha256(message);
  final buffer = StringBuffer();
  for (final word in h) {
    buffer.write(u32(word).toRadixString(16).padLeft(8, '0'));
  }
  return buffer.toString();
}

List<int> _sha256(List<int> message) {
  final h = List<int>.from(_iv);
  final bitLen = message.length * 8;
  if (bitLen < 0 || message.length > broadcastLegalizeHashMaxBytes) {
    throw ArgumentError.value(message.length, 'message.length');
  }
  final padded = <int>[...message, 0x80];
  while ((padded.length % 64) != 56) {
    padded.add(0);
  }
  // 64-bit big-endian length, written as two 32-bit words so we never
  // construct a value above 2^53 - 1 in a single literal.
  final lo = u32(bitLen);
  final hi = bitLen ~/ 0x100000000;
  padded.addAll(_u32be(hi));
  padded.addAll(_u32be(lo));

  for (var offset = 0; offset < padded.length; offset += 64) {
    final w = List<int>.filled(64, 0);
    for (var i = 0; i < 16; i++) {
      final p = offset + i * 4;
      w[i] = u32(
        (padded[p] << 24) |
            (padded[p + 1] << 16) |
            (padded[p + 2] << 8) |
            padded[p + 3],
      );
    }
    for (var i = 16; i < 64; i++) {
      w[i] = add32(
        add32(add32(_sigma1(w[i - 2]), w[i - 7]), _sigma0(w[i - 15])),
        w[i - 16],
      );
    }
    var a = h[0];
    var b = h[1];
    var c = h[2];
    var d = h[3];
    var e = h[4];
    var f = h[5];
    var g = h[6];
    var hh = h[7];
    for (var i = 0; i < 64; i++) {
      final t1 = add32(
        add32(add32(add32(hh, _sum1(e)), _ch(e, f, g)), _k[i]),
        w[i],
      );
      final t2 = add32(_sum0(a), _maj(a, b, c));
      hh = g;
      g = f;
      f = e;
      e = add32(d, t1);
      d = c;
      c = b;
      b = a;
      a = add32(t1, t2);
    }
    h[0] = add32(h[0], a);
    h[1] = add32(h[1], b);
    h[2] = add32(h[2], c);
    h[3] = add32(h[3], d);
    h[4] = add32(h[4], e);
    h[5] = add32(h[5], f);
    h[6] = add32(h[6], g);
    h[7] = add32(h[7], hh);
  }
  return h;
}

/// Conservative byte cap so `length * 8` stays inside the JS-safe
/// integer range. Far above any plan JSON we emit.
const broadcastLegalizeHashMaxBytes = 0x100000;

int add32(int a, int b) => u32(u32(a) + u32(b));

List<int> _u32be(int value) {
  final v = u32(value);
  return <int>[(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];
}

int _rotr32(int x, int n) {
  final u = u32(x);
  final low = u >> n;
  final highBits = u & ((1 << n) - 1);
  final high = highBits << (32 - n);
  return u32(low | high);
}

int _sigma0(int x) => _rotr32(x, 7) ^ _rotr32(x, 18) ^ (u32(x) >> 3);
int _sigma1(int x) => _rotr32(x, 17) ^ _rotr32(x, 19) ^ (u32(x) >> 10);
int _sum0(int x) => _rotr32(x, 2) ^ _rotr32(x, 13) ^ _rotr32(x, 22);
int _sum1(int x) => _rotr32(x, 6) ^ _rotr32(x, 11) ^ _rotr32(x, 25);
int _ch(int x, int y, int z) => u32((u32(x) & u32(y)) ^ (u32(~x) & u32(z)));
int _maj(int x, int y, int z) =>
    u32((u32(x) & u32(y)) ^ (u32(x) & u32(z)) ^ (u32(y) & u32(z)));

const _iv = <int>[
  0x6a09e667,
  0xbb67ae85,
  0x3c6ef372,
  0xa54ff53a,
  0x510e527f,
  0x9b05688c,
  0x1f83d9ab,
  0x5be0cd19,
];

const _k = <int>[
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
