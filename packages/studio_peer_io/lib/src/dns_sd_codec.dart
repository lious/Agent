import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_io/peer_discovery.dart';

const String dnsSdServiceType = '_studio-collab._tcp.local';
const int dnsSdTypeA = 1;
const int dnsSdTypePtr = 12;
const int dnsSdTypeTxt = 16;
const int dnsSdTypeSrv = 33;
const int dnsSdTypeAny = 255;
const int dnsSdClassIn = 1;
const int dnsSdClassInFlush = 0x8001;
const int dnsSdTtlPtrTxt = 4500;
const int dnsSdTtlSrvA = 120;

final class DnsSdQuestion {
  const DnsSdQuestion({
    required this.name,
    required this.type,
    required this.qu,
  });

  final String name;
  final int type;
  final bool qu;
}

final class DnsSdRawRecord {
  const DnsSdRawRecord({
    required this.name,
    required this.type,
    required this.dnsClass,
    required this.ttl,
    required this.rdata,
  });

  final String name;
  final int type;
  final int dnsClass;
  final int ttl;
  final Uint8List rdata;
}

final class DnsSdDecodedPacket {
  const DnsSdDecodedPacket({
    required this.isResponse,
    required this.questions,
    required this.records,
    required this.rawRecords,
  });

  final bool isResponse;
  final List<DnsSdQuestion> questions;
  final List<PeerDiscoveryRecord> records;
  final List<DnsSdRawRecord> rawRecords;
}

void _validateRecord(PeerDiscoveryRecord record) {
  final nameBytes = utf8.encode(record.serviceName);
  if (nameBytes.isEmpty ||
      nameBytes.length > 63 ||
      record.serviceName.contains('.') ||
      record.serviceName.contains('\u0000')) {
    throw const StudioException('PEER_DISCOVERY_RECORD_INVALID');
  }
  final parts = record.host.split('.');
  if (parts.length != 4) {
    throw const StudioException('PEER_DISCOVERY_RECORD_INVALID');
  }
  for (final part in parts) {
    final value = int.tryParse(part);
    if (value == null || value < 0 || value > 255) {
      throw const StudioException('PEER_DISCOVERY_RECORD_INVALID');
    }
  }
  if (record.port < 1 || record.port > 65535) {
    throw const StudioException('PEER_DISCOVERY_RECORD_INVALID');
  }
}

void _writeU16(BytesBuilder out, int value) {
  out.addByte((value >> 8) & 0xff);
  out.addByte(value & 0xff);
}

void _writeU32(BytesBuilder out, int value) {
  out.addByte((value >> 24) & 0xff);
  out.addByte((value >> 16) & 0xff);
  out.addByte((value >> 8) & 0xff);
  out.addByte(value & 0xff);
}

void _writeName(BytesBuilder out, String name) {
  if (name.isEmpty) {
    out.addByte(0);
    return;
  }
  for (final label in name.split('.')) {
    final bytes = utf8.encode(label);
    if (bytes.isEmpty || bytes.length > 63) {
      throw const StudioException('PEER_DISCOVERY_RECORD_INVALID');
    }
    out.addByte(bytes.length);
    out.add(bytes);
  }
  out.addByte(0);
}

Uint8List _ipv4Bytes(String host) {
  final parts = host.split('.');
  return Uint8List.fromList([
    for (final part in parts) int.parse(part),
  ]);
}

Uint8List _txtRdata(PeerDiscoveryRecord record) {
  final entries = <String>[
    'name=${record.serviceName}',
    'port=${record.port}',
    'fp=${record.fingerprintPrefix}',
    'v=${record.protocolVersion}',
  ];
  final out = BytesBuilder(copy: false);
  for (final entry in entries) {
    final bytes = utf8.encode(entry);
    if (bytes.length > 255) {
      throw const StudioException('PEER_DISCOVERY_RECORD_INVALID');
    }
    out.addByte(bytes.length);
    out.add(bytes);
  }
  return out.toBytes();
}

Uint8List _srvRdata(PeerDiscoveryRecord record) {
  final out = BytesBuilder(copy: false);
  _writeU16(out, 0); // priority
  _writeU16(out, 0); // weight
  _writeU16(out, record.port);
  _writeName(out, '${record.serviceName}.local');
  return out.toBytes();
}

void _writeRr(
  BytesBuilder out, {
  required String name,
  required int type,
  required int dnsClass,
  required int ttl,
  required Uint8List rdata,
}) {
  _writeName(out, name);
  _writeU16(out, type);
  _writeU16(out, dnsClass);
  _writeU32(out, ttl);
  _writeU16(out, rdata.length);
  out.add(rdata);
}

String _instanceName(PeerDiscoveryRecord record) =>
    '${record.serviceName}.$dnsSdServiceType';

String _hostName(PeerDiscoveryRecord record) => '${record.serviceName}.local';

Uint8List encodeDnsSdAnnouncement(
  PeerDiscoveryRecord record, {
  int ttlPtrTxt = dnsSdTtlPtrTxt,
  int ttlSrvA = dnsSdTtlSrvA,
}) {
  _validateRecord(record);
  final out = BytesBuilder(copy: false);
  // Header: id=0, flags=0x8400, QD=0, AN=3, NS=0, AR=1
  _writeU16(out, 0);
  _writeU16(out, 0x8400);
  _writeU16(out, 0);
  _writeU16(out, 3);
  _writeU16(out, 0);
  _writeU16(out, 1);

  final instance = _instanceName(record);
  final hostName = _hostName(record);

  // PTR
  final ptrRdata = BytesBuilder(copy: false);
  _writeName(ptrRdata, instance);
  _writeRr(
    out,
    name: dnsSdServiceType,
    type: dnsSdTypePtr,
    dnsClass: dnsSdClassIn,
    ttl: ttlPtrTxt,
    rdata: ptrRdata.toBytes(),
  );

  // SRV
  _writeRr(
    out,
    name: instance,
    type: dnsSdTypeSrv,
    dnsClass: dnsSdClassInFlush,
    ttl: ttlSrvA,
    rdata: _srvRdata(record),
  );

  // TXT
  _writeRr(
    out,
    name: instance,
    type: dnsSdTypeTxt,
    dnsClass: dnsSdClassInFlush,
    ttl: ttlPtrTxt,
    rdata: _txtRdata(record),
  );

  // A
  _writeRr(
    out,
    name: hostName,
    type: dnsSdTypeA,
    dnsClass: dnsSdClassInFlush,
    ttl: ttlSrvA,
    rdata: _ipv4Bytes(record.host),
  );

  return out.toBytes();
}

Uint8List encodeDnsSdGoodbye(PeerDiscoveryRecord record) =>
    encodeDnsSdAnnouncement(record, ttlPtrTxt: 0, ttlSrvA: 0);

Uint8List encodeDnsSdProbe(PeerDiscoveryRecord record) {
  _validateRecord(record);
  final out = BytesBuilder(copy: false);
  // Header: id=0, flags=0, QD=1, AN=0, NS=3, AR=0
  _writeU16(out, 0);
  _writeU16(out, 0);
  _writeU16(out, 1);
  _writeU16(out, 0);
  _writeU16(out, 3);
  _writeU16(out, 0);

  final instance = _instanceName(record);
  final hostName = _hostName(record);

  _writeName(out, instance);
  _writeU16(out, dnsSdTypeAny);
  _writeU16(out, dnsSdClassIn);

  _writeRr(
    out,
    name: instance,
    type: dnsSdTypeSrv,
    dnsClass: dnsSdClassInFlush,
    ttl: dnsSdTtlSrvA,
    rdata: _srvRdata(record),
  );
  _writeRr(
    out,
    name: instance,
    type: dnsSdTypeTxt,
    dnsClass: dnsSdClassInFlush,
    ttl: dnsSdTtlPtrTxt,
    rdata: _txtRdata(record),
  );
  _writeRr(
    out,
    name: hostName,
    type: dnsSdTypeA,
    dnsClass: dnsSdClassInFlush,
    ttl: dnsSdTtlSrvA,
    rdata: _ipv4Bytes(record.host),
  );

  return out.toBytes();
}

Uint8List encodeDnsSdBrowseQuery() {
  final out = BytesBuilder(copy: false);
  _writeU16(out, 0);
  _writeU16(out, 0);
  _writeU16(out, 1);
  _writeU16(out, 0);
  _writeU16(out, 0);
  _writeU16(out, 0);
  _writeName(out, dnsSdServiceType);
  _writeU16(out, dnsSdTypePtr);
  _writeU16(out, dnsSdClassIn);
  return out.toBytes();
}

Uint8List encodeDnsSdQuery({
  required String name,
  required int type,
  bool qu = false,
}) {
  final out = BytesBuilder(copy: false);
  _writeU16(out, 0);
  _writeU16(out, 0);
  _writeU16(out, 1);
  _writeU16(out, 0);
  _writeU16(out, 0);
  _writeU16(out, 0);
  _writeName(out, name);
  _writeU16(out, type);
  _writeU16(out, qu ? (dnsSdClassIn | 0x8000) : dnsSdClassIn);
  return out.toBytes();
}

final class _Reader {
  _Reader(this.data);
  final Uint8List data;
  var offset = 0;
  var failed = false;

  int? u8() {
    if (failed || offset >= data.length) {
      failed = true;
      return null;
    }
    return data[offset++];
  }

  int? u16() {
    final hi = u8();
    final lo = u8();
    if (hi == null || lo == null) return null;
    return (hi << 8) | lo;
  }

  int? u32() {
    final a = u8();
    final b = u8();
    final c = u8();
    final d = u8();
    if (a == null || b == null || c == null || d == null) return null;
    return (a << 24) | (b << 16) | (c << 8) | d;
  }

  Uint8List? bytes(int length) {
    if (failed || length < 0 || offset + length > data.length) {
      failed = true;
      return null;
    }
    final out = data.sublist(offset, offset + length);
    offset += length;
    return out;
  }

  String? readName({int depth = 0}) {
    if (failed || depth > 10) {
      failed = true;
      return null;
    }
    final labels = <String>[];
    while (true) {
      final length = u8();
      if (length == null) return null;
      if (length == 0) {
        return labels.join('.');
      }
      final top = length & 0xc0;
      if (top == 0xc0) {
        final second = u8();
        if (second == null) return null;
        final pointer = ((length & 0x3f) << 8) | second;
        if (pointer >= data.length) {
          failed = true;
          return null;
        }
        final saved = offset;
        offset = pointer;
        final rest = readName(depth: depth + 1);
        offset = saved;
        if (rest == null) return null;
        if (labels.isEmpty) return rest;
        if (rest.isEmpty) return labels.join('.');
        return '${labels.join('.')}.$rest';
      }
      if (top != 0) {
        failed = true;
        return null;
      }
      final label = bytes(length);
      if (label == null) return null;
      labels.add(utf8.decode(label, allowMalformed: false));
    }
  }
}

String _foldAscii(String value) {
  final buffer = StringBuffer();
  for (final unit in value.codeUnits) {
    if (unit >= 0x41 && unit <= 0x5a) {
      buffer.writeCharCode(unit + 0x20);
    } else {
      buffer.writeCharCode(unit);
    }
  }
  return buffer.toString();
}

bool dnsSdNamesEqual(String a, String b) => _foldAscii(a) == _foldAscii(b);

Map<String, String> _parseTxt(Uint8List rdata) {
  final out = <String, String>{};
  var i = 0;
  while (i < rdata.length) {
    final length = rdata[i++];
    if (i + length > rdata.length) return {};
    final entry = utf8.decode(rdata.sublist(i, i + length));
    i += length;
    final eq = entry.indexOf('=');
    if (eq <= 0) continue;
    final key = entry.substring(0, eq);
    final value = entry.substring(eq + 1);
    out[key] = value;
  }
  return out;
}

({int port, String target})? _parseSrv(Uint8List rdata) {
  if (rdata.length < 7) return null;
  final port = (rdata[4] << 8) | rdata[5];
  final reader = _Reader(rdata);
  reader.offset = 6;
  final target = reader.readName();
  if (target == null || reader.failed) return null;
  return (port: port, target: target);
}

String? _ipv4String(Uint8List rdata) {
  if (rdata.length != 4) return null;
  return '${rdata[0]}.${rdata[1]}.${rdata[2]}.${rdata[3]}';
}

DnsSdDecodedPacket decodeDnsSdPacket(Uint8List data) {
  final empty = const DnsSdDecodedPacket(
    isResponse: false,
    questions: [],
    records: [],
    rawRecords: [],
  );
  if (data.length < 12) return empty;
  final reader = _Reader(data);
  reader.u16(); // id
  final flags = reader.u16();
  final qd = reader.u16();
  final an = reader.u16();
  final ns = reader.u16();
  final ar = reader.u16();
  if (flags == null || qd == null || an == null || ns == null || ar == null) {
    return empty;
  }
  final isResponse = (flags & 0x8000) != 0;
  final questions = <DnsSdQuestion>[];
  for (var i = 0; i < qd; i++) {
    final name = reader.readName();
    final type = reader.u16();
    final cls = reader.u16();
    if (name == null || type == null || cls == null || reader.failed) {
      return empty;
    }
    questions.add(DnsSdQuestion(
      name: name,
      type: type,
      qu: (cls & 0x8000) != 0,
    ));
  }

  final rawRecords = <DnsSdRawRecord>[];
  for (var i = 0; i < an + ns + ar; i++) {
    final name = reader.readName();
    final type = reader.u16();
    final cls = reader.u16();
    final ttl = reader.u32();
    final rdlen = reader.u16();
    if (name == null ||
        type == null ||
        cls == null ||
        ttl == null ||
        rdlen == null) {
      return empty;
    }
    final rdata = reader.bytes(rdlen);
    if (rdata == null || reader.failed) return empty;
    rawRecords.add(DnsSdRawRecord(
      name: name,
      type: type,
      dnsClass: cls,
      ttl: ttl,
      rdata: rdata,
    ));
  }

  // Assemble PeerDiscoveryRecord from PTR/SRV/TXT/A.
  final ptrTargets = <String>{};
  final srvByInstance = <String, ({int port, String target, int ttl})>{};
  final txtByInstance = <String, ({Map<String, String> map, int ttl})>{};
  final aByHost = <String, ({String host, int ttl})>{};

  for (final rr in rawRecords) {
    if (rr.type == dnsSdTypePtr && dnsSdNamesEqual(rr.name, dnsSdServiceType)) {
      final targetReader = _Reader(rr.rdata);
      final target = targetReader.readName();
      if (target != null && !targetReader.failed) {
        ptrTargets.add(target);
      }
    } else if (rr.type == dnsSdTypeSrv) {
      final parsed = _parseSrv(rr.rdata);
      if (parsed != null) {
        srvByInstance[_foldAscii(rr.name)] = (
          port: parsed.port,
          target: parsed.target,
          ttl: rr.ttl,
        );
      }
    } else if (rr.type == dnsSdTypeTxt) {
      final map = _parseTxt(rr.rdata);
      txtByInstance[_foldAscii(rr.name)] = (map: map, ttl: rr.ttl);
    } else if (rr.type == dnsSdTypeA) {
      final ip = _ipv4String(rr.rdata);
      if (ip != null) {
        aByHost[_foldAscii(rr.name)] = (host: ip, ttl: rr.ttl);
      }
    }
  }

  // Also consider SRV names as instances even without PTR (answers to direct queries).
  final instances = <String>{
    ...ptrTargets,
    ...srvByInstance.keys.map((k) {
      // recover original casing from raw if possible
      for (final rr in rawRecords) {
        if (rr.type == dnsSdTypeSrv && _foldAscii(rr.name) == k) return rr.name;
      }
      return k;
    }),
  };

  final records = <PeerDiscoveryRecord>[];
  for (final instance in instances) {
    final folded = _foldAscii(instance);
    final srv = srvByInstance[folded];
    final txt = txtByInstance[folded];
    if (srv == null || txt == null) continue;
    if (srv.ttl == 0 || txt.ttl == 0) continue;
    final map = txt.map;
    final hasPasscode = map.keys.any((k) => _foldAscii(k) == 'passcode');
    if (hasPasscode) continue;
    final txtPort = map['port'];
    if (txtPort != null) {
      final parsedPort = int.tryParse(txtPort);
      if (parsedPort == null || parsedPort != srv.port) continue;
    }
    final fp = map['fp'];
    final ver = map['v'];
    if (fp == null || fp.isEmpty || ver == null || ver.isEmpty) continue;
    final a = aByHost[_foldAscii(srv.target)];
    if (a == null || a.ttl == 0) continue;
    final labels = instance.split('.');
    final serviceName = map['name'] ?? (labels.isEmpty ? instance : labels.first);
    records.add(PeerDiscoveryRecord(
      serviceName: serviceName,
      host: a.host,
      port: srv.port,
      fingerprintPrefix: fp,
      protocolVersion: ver,
    ));
  }

  return DnsSdDecodedPacket(
    isResponse: isResponse,
    questions: questions,
    records: records,
    rawRecords: rawRecords,
  );
}
