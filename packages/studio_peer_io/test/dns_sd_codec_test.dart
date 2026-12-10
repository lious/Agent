import 'dart:typed_data';

import 'package:studio_peer_io/peer_discovery.dart';
import 'package:studio_peer_io/src/dns_sd_codec.dart';
import 'package:test/test.dart';

const announceHex =
    '0000840000000003000000010e5f73747564696f2d636f6c6c6162045f746370056c6f63616c00000c000100001194002b0f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c000f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c000021800100000078001d0000000020fb0f73747564696f2d6131623263336434056c6f63616c000f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c0000108001000011940037146e616d653d73747564696f2d613162326333643409706f72743d383434330f66703d61316232633364346535663607763d312e302e300f73747564696f2d6131623263336434056c6f63616c0000018001000000780004c0a80108';

const probeHex =
    '0000000000010000000300000f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c0000ff00010f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c000021800100000078001d0000000020fb0f73747564696f2d6131623263336434056c6f63616c000f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c0000108001000011940037146e616d653d73747564696f2d613162326333643409706f72743d383434330f66703d61316232633364346535663607763d312e302e300f73747564696f2d6131623263336434056c6f63616c0000018001000000780004c0a80108';

const browseHex =
    '0000000000010000000000000e5f73747564696f2d636f6c6c6162045f746370056c6f63616c00000c0001';

Uint8List hex(String value) {
  final out = Uint8List(value.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(value.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

const sample = PeerDiscoveryRecord(
  serviceName: 'studio-a1b2c3d4',
  host: '192.168.1.8',
  port: 8443,
  fingerprintPrefix: 'a1b2c3d4e5f6',
  protocolVersion: '1.0.0',
);

void main() {
  test('announcement, probe, and browse query match the design bytes', () {
    expect(encodeDnsSdAnnouncement(sample), hex(announceHex));
    expect(encodeDnsSdProbe(sample), hex(probeHex));
    expect(encodeDnsSdBrowseQuery(), hex(browseHex));
  });

  test('decoding the announcement rebuilds the sample record', () {
    final decoded = decodeDnsSdPacket(hex(announceHex));
    expect(decoded.records, hasLength(1));
    final record = decoded.records.single;
    expect(record.serviceName, sample.serviceName);
    expect(record.host, sample.host);
    expect(record.port, sample.port);
    expect(record.fingerprintPrefix, sample.fingerprintPrefix);
    expect(record.protocolVersion, sample.protocolVersion);
  });

  test('goodbye matches announcement with zero TTLs', () {
    final goodbye = encodeDnsSdGoodbye(sample);
    final announce = encodeDnsSdAnnouncement(sample);
    expect(goodbye.length, announce.length);
    // Same shape; TTLs differ (four records → four TTL fields).
    expect(decodeDnsSdPacket(goodbye).records, isEmpty);
  });
}
