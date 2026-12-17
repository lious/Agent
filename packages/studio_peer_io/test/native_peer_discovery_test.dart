import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_io/peer_discovery.dart';
import 'package:studio_peer_io/src/dns_sd_codec.dart';
import 'package:test/test.dart';

const announceHex =
    '0000840000000003000000010e5f73747564696f2d636f6c6c6162045f746370056c6f63616c00000c000100001194002b0f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c000f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c000021800100000078001d0000000020fb0f73747564696f2d6131623263336434056c6f63616c000f73747564696f2d61316232633364340e5f73747564696f2d636f6c6c6162045f746370056c6f63616c0000108001000011940037146e616d653d73747564696f2d613162326333643409706f72743d383434330f66703d61316232633364346535663607763d312e302e300f73747564696f2d6131623263336434056c6f63616c0000018001000000780004c0a80108';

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

void expectRecord(PeerDiscoveryRecord actual, PeerDiscoveryRecord expected) {
  expect(actual.serviceName, expected.serviceName);
  expect(actual.host, expected.host);
  expect(actual.port, expected.port);
  expect(actual.fingerprintPrefix, expected.fingerprintPrefix);
  expect(actual.protocolVersion, expected.protocolVersion);
}

void main() {
  test('native discovery refuses to invent devices when multicast is unavailable',
      () async {
    final discovery =
        NativeMdnsPeerDiscovery(multicastAvailable: () async => false);
    await expectLater(
      discovery.advertise(sample),
      throwsA(isA<StudioException>()
          .having((e) => e.code, 'code', 'PEER_DISCOVERY_UNAVAILABLE')),
    );
  });

  test('browse stream reports unavailable instead of listing devices', () async {
    final discovery =
        NativeMdnsPeerDiscovery(multicastAvailable: () async => false);
    await expectLater(
      discovery.browse(),
      emitsError(isA<StudioException>()
          .having((e) => e.code, 'code', 'PEER_DISCOVERY_UNAVAILABLE')),
    );
  });

  test('browse merge emits once, drops goodbye', () {
    final merge = DnsSdBrowseMerge();
    final first = decodeDnsSdPacket(hex(announceHex)).records;
    expect(first, hasLength(1));
    final emitted = merge.ingest(first);
    expect(emitted, hasLength(1));
    expectRecord(emitted.single, sample);
    expect(merge.ingest(first), isEmpty);

    final goodbye = decodeDnsSdPacket(encodeDnsSdGoodbye(sample));
    expect(merge.ingestRaw(goodbye.rawRecords), isEmpty);
    expect(merge.knownServiceNames, isEmpty);

    final again = merge.ingest(decodeDnsSdPacket(hex(announceHex)).records);
    expect(again, hasLength(1));
    expectRecord(again.single, sample);
  });

  test('decode drops TXT passcode instances', () {
    // Mutate TXT to include passcode=secret while keeping structure.
    final original = hex(announceHex);
    final txt = 'name=studio-a1b2c3d4port=8443fp=a1b2c3d4e5f6v=1.0.0passcode=x';
    // Use codec announce then re-decode after building via raw would be fragile;
    // instead build a packet with encode then verify decode of a handmade txt
    // by announcing and checking passcode key rejection through parse helper path.
    // Direct: encode announcement, decode OK; then craft TXT-only synthetic via
    // encodeDnsSdAnnouncement is clean — inject by decoding and ensuring our
    // public decode rejects when passcode present in a rebuilt buffer.
    final base = encodeDnsSdAnnouncement(sample);
    expect(decodeDnsSdPacket(base).records, hasLength(1));
    // Rebuild announcement bytes replacing TXT rdata with one that has passcode.
    final withPass = _announceWithExtraTxt('passcode=secret');
    expect(decodeDnsSdPacket(withPass).records, isEmpty);
    expect(original.length, greaterThan(100));
    expect(txt, contains('passcode'));
  });
}

Uint8List _announceWithExtraTxt(String extra) {
  // Manual announce with 5 txt strings including passcode.
  final record = sample;
  final name = record.serviceName;
  final instance = '$name._studio-collab._tcp.local';
  final hostName = '$name.local';
  final entries = [
    'name=$name',
    'port=${record.port}',
    'fp=${record.fingerprintPrefix}',
    'v=${record.protocolVersion}',
    extra,
  ];
  final txt = BytesBuilder();
  for (final e in entries) {
    final b = e.codeUnits;
    txt.addByte(b.length);
    txt.add(b);
  }
  final out = BytesBuilder();
  void u16(int v) {
    out.addByte((v >> 8) & 0xff);
    out.addByte(v & 0xff);
  }

  void u32(int v) {
    out.addByte((v >> 24) & 0xff);
    out.addByte((v >> 16) & 0xff);
    out.addByte((v >> 8) & 0xff);
    out.addByte(v & 0xff);
  }

  void writeName(String n) {
    for (final label in n.split('.')) {
      final b = label.codeUnits;
      out.addByte(b.length);
      out.add(b);
    }
    out.addByte(0);
  }

  void rr(String n, int type, int cls, int ttl, List<int> rdata) {
    writeName(n);
    u16(type);
    u16(cls);
    u32(ttl);
    u16(rdata.length);
    out.add(rdata);
  }

  u16(0);
  u16(0x8400);
  u16(0);
  u16(3);
  u16(0);
  u16(1);
  final ptrR = BytesBuilder();
  for (final label in instance.split('.')) {
    final b = label.codeUnits;
    ptrR.addByte(b.length);
    ptrR.add(b);
  }
  ptrR.addByte(0);
  rr('_studio-collab._tcp.local', 12, 1, 4500, ptrR.toBytes());
  final srv = BytesBuilder();
  u16_to(srv, 0);
  u16_to(srv, 0);
  u16_to(srv, record.port);
  for (final label in hostName.split('.')) {
    final b = label.codeUnits;
    srv.addByte(b.length);
    srv.add(b);
  }
  srv.addByte(0);
  rr(instance, 33, 0x8001, 120, srv.toBytes());
  rr(instance, 16, 0x8001, 4500, txt.toBytes());
  rr(hostName, 1, 0x8001, 120, [192, 168, 1, 8]);
  return out.toBytes();
}

void u16_to(BytesBuilder out, int v) {
  out.addByte((v >> 8) & 0xff);
  out.addByte(v & 0xff);
}
