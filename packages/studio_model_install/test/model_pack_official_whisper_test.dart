import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

Matcher code(String value, [String? path]) {
  var matcher = isA<StudioException>().having((e) => e.code, 'code', value);
  if (path != null) {
    matcher = matcher.having((e) => e.path, 'path', path);
  }
  return throwsA(matcher);
}

const fixtureId = 'fixture.official';
const fixtureVersion = '1.0.0';
const fixturePayload = <int>[
  0,
  1,
  2,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
];

OfficialModelPackPin fixturePin(Uri url, List<int> payload) {
  return OfficialModelPackPin(
    packId: fixtureId,
    version: fixtureVersion,
    payloadUrl: url,
    filename: 'fixture.bin',
    sizeBytes: payload.length,
    digestSha256: sha256Hex(payload),
    payloadKind: 'ggml',
    licenseEvidence: ModelLicenseEvidence(
      status: 'unknown',
      licenseId: 'mit',
      termsSha256:
          'b5d65a59060e68c4ff940e1eddfa6f94b2d68fdf58ed7f4dd57721c997e35e9d',
      evidenceUrl:
          'https://raw.githubusercontent.com/openai/whisper/main/LICENSE',
    ),
  );
}

void main() {
  test('official whisper-base pin matches the recorded upstream artifact', () {
    final pin = officialWhisperBasePin;
    expect(pin.packId, packWhisperBase);
    expect(pin.packId, 'whisper-base@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin',
    );
    expect(pin.filename, 'ggml-base.bin');
    expect(pin.sizeBytes, 147951465);
    expect(
      pin.digestSha256,
      '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe',
    );
    expect(pin.payloadKind, 'ggml');
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'mit');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(
      pin.licenseEvidence.termsSha256,
      'b5d65a59060e68c4ff940e1eddfa6f94b2d68fdf58ed7f4dd57721c997e35e9d',
    );
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://raw.githubusercontent.com/openai/whisper/main/LICENSE',
    );
    expect(officialStudioPackPins[packWhisperBase], same(pin));
    expect(officialStudioPackPins.containsKey(packWhisperBase), isTrue);
  });

  test('upstream digest install does not use a Studio signature', () async {
    final url = Uri.parse('http://127.0.0.1/fixture.bin');
    final pin = fixturePin(url, fixturePayload);
    final store = MemoryModelPackStore();
    final installer = ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(fixturePayload),
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
      chunkSize: 4,
    );
    final record = await installer.downloadAndInstall(
      payloadUrl: url,
      manifest: pin.toManifest(),
    );
    expect(record.installed, isTrue);
    expect(record.licenseStatus, 'unknown');
    expect(record.warnings, [licenseEvidenceMissing]);
    expect(record.grantRef, isNull);
    expect(store.installedBytes(fixtureId), fixturePayload);
    expect(installer.isInstalled(fixtureId), isTrue);
    installer.assertManualEditAllowed();
    expect(installer.paidCloudAutoPromoted, isFalse);
  });

  test('a mismatched official url or digest is refused and isolated', () async {
    final url = Uri.parse('http://127.0.0.1/fixture.bin');
    final other = Uri.parse('http://127.0.0.1/other.bin');
    final pin = fixturePin(url, fixturePayload);
    final store = MemoryModelPackStore();
    final installer = ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(fixturePayload),
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
      chunkSize: 4,
    );
    await expectLater(
      installer.downloadAndInstall(
        payloadUrl: other,
        manifest: pin.toManifest(),
      ),
      code(modelPackBadSignature, 'upstreamPin'),
    );
    expect(store.hasInstalled(fixtureId), isFalse);
    expect(store.isIsolated(fixtureId, fixtureVersion), isTrue);

    final tampered = ModelInstallManifest(
      packId: fixtureId,
      version: fixtureVersion,
      digestSha256: sha256Hex(List<int>.from(fixturePayload)..[0] = 9),
      sizeBytes: fixturePayload.length,
      verifyKind: ModelPackVerifyKind.upstreamDigest,
    );
    final store2 = MemoryModelPackStore();
    final installer2 = ModelPackInstaller(
      store: store2,
      transport: MemoryModelPackTransport(fixturePayload),
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
      chunkSize: 4,
    );
    await expectLater(
      installer2.downloadAndInstall(payloadUrl: url, manifest: tampered),
      code(modelPackBadSignature, 'upstreamPin'),
    );
    expect(store2.hasInstalled(fixtureId), isFalse);
  });

  test('uninstall removes an installed pack and then names a miss', () async {
    final url = Uri.parse('http://127.0.0.1/fixture.bin');
    final pin = fixturePin(url, fixturePayload);
    final store = MemoryModelPackStore();
    final installer = ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(fixturePayload),
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
      chunkSize: 4,
    );
    await installer.downloadAndInstall(
      payloadUrl: url,
      manifest: pin.toManifest(),
    );
    installer.uninstall(fixtureId);
    expect(store.hasInstalled(fixtureId), isFalse);
    expect(
      () => installer.uninstall(fixtureId),
      code(modelNotInstalled, fixtureId),
    );
  });

  test('filesystem store resumes, installs, and uninstalls on disk', () async {
    final dir = Directory.systemTemp.createTempSync('studio-pack-store-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final url = Uri.parse('http://127.0.0.1/fixture.bin');
    final pin = fixturePin(url, fixturePayload);
    final store = FilesystemModelPackStore(
      dir,
      availableBytesOverride: 1 << 20,
    );
    final failing = MemoryModelPackTransport(
      fixturePayload,
      failAfterChunks: 2,
    );
    final first = ModelPackInstaller(
      store: store,
      transport: failing,
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
      chunkSize: 4,
    );
    await expectLater(
      first.downloadAndInstall(payloadUrl: url, manifest: pin.toManifest()),
      code(modelPackTransferInterrupted),
    );
    expect(store.hasInstalled(fixtureId), isFalse);
    expect(store.stagingLength(fixtureId, fixtureVersion), 8);

    final record = await ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(fixturePayload),
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
      chunkSize: 4,
    ).downloadAndInstall(payloadUrl: url, manifest: pin.toManifest());
    expect(record.installed, isTrue);
    expect(record.artifactPath, isNotNull);
    expect(File(record.artifactPath!).existsSync(), isTrue);
    expect(store.installedBytes(fixtureId), fixturePayload);
    expect(File(record.artifactPath!).uri.pathSegments.last, 'fixture.bin');

    ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(fixturePayload),
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
    ).uninstall(fixtureId);
    expect(store.hasInstalled(fixtureId), isFalse);
    expect(File(record.artifactPath!).existsSync(), isFalse);
  });

  test('HTTP Range transport serves slices and follows a redirect', () async {
    final payload = fixturePayload;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((request) async {
      if (request.uri.path == '/redirect') {
        request.response.statusCode = HttpStatus.temporaryRedirect;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          '/fixture.bin',
        );
        await request.response.close();
        return;
      }
      final range = request.headers.value(HttpHeaders.rangeHeader);
      if (range == null || !range.startsWith('bytes=')) {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
        return;
      }
      final parts = range.substring('bytes='.length).split('-');
      final start = int.parse(parts[0]);
      final end = int.parse(parts[1]);
      final lo = start.clamp(0, payload.length - 1);
      final hi = end.clamp(0, payload.length - 1);
      request.response.statusCode = HttpStatus.partialContent;
      request.response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $lo-$hi/${payload.length}',
      );
      request.response.add(payload.sublist(lo, hi + 1));
      await request.response.close();
    });

    final url = Uri.parse('http://127.0.0.1:${server.port}/redirect');
    final pin = fixturePin(url, payload);
    final dir = Directory.systemTemp.createTempSync('studio-pack-http-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final transport = HttpRangeModelPackTransport();
    addTearDown(transport.close);
    final record = await ModelPackInstaller(
      store: FilesystemModelPackStore(dir, availableBytesOverride: 1 << 20),
      transport: transport,
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
      chunkSize: 4,
    ).downloadAndInstall(payloadUrl: url, manifest: pin.toManifest());
    expect(record.installed, isTrue);
    expect(File(record.artifactPath!).readAsBytesSync(), payload);
  });

  test('insufficient disk refuses an official-size remaining budget', () async {
    final url = Uri.parse('http://127.0.0.1/fixture.bin');
    final pin = fixturePin(url, fixturePayload);
    final store = MemoryModelPackStore(availableBytes: 0);
    final installer = ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(fixturePayload),
      trustedSignatures: const {},
      officialPins: {fixtureId: pin},
      chunkSize: 4,
    );
    await expectLater(
      installer.downloadAndInstall(payloadUrl: url, manifest: pin.toManifest()),
      code(modelPackDiskInsufficient, fixtureId),
    );
    expect(store.hasInstalled(fixtureId), isFalse);
  });
}
