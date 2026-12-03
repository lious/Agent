/// Pure Dart SHA-256 (FIPS 180-4). Web-safe: no dart IO library.
library;

/// Incremental SHA-256 hasher over byte sequences.
///
/// Digest output is the standard 32-byte value; [digestHex] is the
/// 64-character lowercase hexadecimal encoding.
final class Sha256Hasher {
  Sha256Hasher() {
    reset();
  }

  static const List<int> _k = [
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

  late List<int> _h;
  late List<int> _block;
  int _blockOffset = 0;
  int _totalBytes = 0;

  /// Reset to the SHA-256 IV so the hasher can be reused.
  void reset() {
    _h = <int>[
      0x6a09e667,
      0xbb67ae85,
      0x3c6ef372,
      0xa54ff53a,
      0x510e527f,
      0x9b05688c,
      0x1f83d9ab,
      0x5be0cd19,
    ];
    _block = List<int>.filled(64, 0);
    _blockOffset = 0;
    _totalBytes = 0;
  }

  /// Absorb [bytes] into the running hash.
  void add(List<int> bytes) {
    for (var i = 0; i < bytes.length; i++) {
      _block[_blockOffset++] = bytes[i] & 0xFF;
      _totalBytes++;
      if (_blockOffset == 64) {
        _process(_h, _block);
        _blockOffset = 0;
      }
    }
  }

  /// 32-byte digest of the data absorbed so far. Does not mutate
  /// the hasher, so more bytes may still be added afterwards.
  List<int> digestBytes() {
    final h = List<int>.from(_h);
    final block = List<int>.from(_block);
    var offset = _blockOffset;
    final total = _totalBytes;

    block[offset++] = 0x80;
    if (offset > 56) {
      while (offset < 64) {
        block[offset++] = 0;
      }
      _process(h, block);
      for (var i = 0; i < 64; i++) {
        block[i] = 0;
      }
      offset = 0;
    }
    while (offset < 56) {
      block[offset++] = 0;
    }
    final bitLength = total * 8;
    for (var i = 0; i < 8; i++) {
      block[63 - i] = (bitLength >> (8 * i)) & 0xFF;
    }
    _process(h, block);

    final out = List<int>.filled(32, 0);
    for (var i = 0; i < 8; i++) {
      final word = h[i];
      out[i * 4] = (word >> 24) & 0xFF;
      out[i * 4 + 1] = (word >> 16) & 0xFF;
      out[i * 4 + 2] = (word >> 8) & 0xFF;
      out[i * 4 + 3] = word & 0xFF;
    }
    return out;
  }

  /// 64-character lowercase hexadecimal digest.
  String digestHex() => bytesToLowerHex(digestBytes());

  /// Hash [bytes] in one shot and return the lowercase hex digest.
  static String hashHex(List<int> bytes) {
    final hasher = Sha256Hasher()..add(bytes);
    return hasher.digestHex();
  }

  /// Hash [chunks] in order and return the lowercase hex digest.
  static String hashChunksHex(Iterable<List<int>> chunks) {
    final hasher = Sha256Hasher();
    for (final chunk in chunks) {
      hasher.add(chunk);
    }
    return hasher.digestHex();
  }
}

/// Encode [bytes] as lowercase hexadecimal without a `0x` prefix.
String bytesToLowerHex(List<int> bytes) {
  final buffer = StringBuffer();
  for (final byte in bytes) {
    buffer.write((byte & 0xFF).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

void _process(List<int> h, List<int> block) {
  final w = List<int>.filled(64, 0);
  for (var i = 0; i < 16; i++) {
    final o = i * 4;
    w[i] =
        ((block[o] & 0xFF) << 24) |
        ((block[o + 1] & 0xFF) << 16) |
        ((block[o + 2] & 0xFF) << 8) |
        (block[o + 3] & 0xFF);
  }
  for (var i = 16; i < 64; i++) {
    w[i] = _add32(
      _add32(_gamma1(w[i - 2]), w[i - 7]),
      _add32(_gamma0(w[i - 15]), w[i - 16]),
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
    final t1 = _add32(
      _add32(_add32(_add32(hh, _sigma1(e)), _ch(e, f, g)), Sha256Hasher._k[i]),
      w[i],
    );
    final t2 = _add32(_sigma0(a), _maj(a, b, c));
    hh = g;
    g = f;
    f = e;
    e = _add32(d, t1);
    d = c;
    c = b;
    b = a;
    a = _add32(t1, t2);
  }

  h[0] = _add32(h[0], a);
  h[1] = _add32(h[1], b);
  h[2] = _add32(h[2], c);
  h[3] = _add32(h[3], d);
  h[4] = _add32(h[4], e);
  h[5] = _add32(h[5], f);
  h[6] = _add32(h[6], g);
  h[7] = _add32(h[7], hh);
}

int _add32(int x, int y) => (x + y) & 0xFFFFFFFF;

int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xFFFFFFFF;

int _shr(int x, int n) => (x >> n) & 0xFFFFFFFF;

int _ch(int x, int y, int z) => ((x & y) ^ ((~x) & z)) & 0xFFFFFFFF;

int _maj(int x, int y, int z) => ((x & y) ^ (x & z) ^ (y & z)) & 0xFFFFFFFF;

int _sigma0(int x) => _rotr(x, 2) ^ _rotr(x, 13) ^ _rotr(x, 22);

int _sigma1(int x) => _rotr(x, 6) ^ _rotr(x, 11) ^ _rotr(x, 25);

int _gamma0(int x) => _rotr(x, 7) ^ _rotr(x, 18) ^ _shr(x, 3);

int _gamma1(int x) => _rotr(x, 17) ^ _rotr(x, 19) ^ _shr(x, 10);
