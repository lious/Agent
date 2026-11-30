import 'dart:io';

import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

const _rev = 'eec1ae6c79877dbd9379285cf8789c9e0879293d';
const _catalog =
    'd82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5';
const _llmSha =
    'b144ef55b51ce8cfb79a73c90dbba0bdaba4e451c0ebcfab20f769264f84a608';
const _licenseSha =
    'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4';

void main() {
  test('official cosyvoice2-0.5b pin matches the recorded official snapshot', () {
    final pin = officialCosyvoice20p5bPin;
    expect(pin.packId, packCosyvoice20p5b);
    expect(pin.packId, 'cosyvoice2-0.5b@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B',
    );
    expect(pin.filename, 'CosyVoice2-0.5B');
    expect(pin.sizeBytes, 4856505002);
    expect(pin.digestSha256, _catalog);
    expect(pin.payloadKind, 'official-snapshot');
    expect(pin.isSnapshot, isTrue);
    expect(pin.artifacts, hasLength(19));
    expect(officialSnapshotCatalogDigest(pin.artifacts), _catalog);
    expect(officialSnapshotSize(pin.artifacts), 4856505002);
    final llm = pin.artifacts.firstWhere(
      (file) => file.relativePath == 'llm.pt',
    );
    expect(
      llm.payloadUrl.toString(),
      'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/$_rev/llm.pt',
    );
    expect(llm.sizeBytes, 2023316821);
    expect(llm.digestSha256, _llmSha);
    expect(llm.payloadKind, 'torch-pth');
    expect(
      pin.artifacts.any((file) => file.relativePath == 'cosyvoice2.yaml'),
      isTrue,
    );
    expect(pin.artifacts.any((file) => file.relativePath == 'flow.pt'), isTrue);
    expect(pin.artifacts.any((file) => file.relativePath == 'hift.pt'), isTrue);
    expect(
      pin.artifacts.any((file) => file.relativePath == 'campplus.onnx'),
      isTrue,
    );
    expect(
      pin.artifacts.any(
        (file) => file.relativePath == 'speech_tokenizer_v2.onnx',
      ),
      isTrue,
    );
    expect(
      pin.artifacts.any(
        (file) => file.relativePath == 'CosyVoice-BlankEN/model.safetensors',
      ),
      isTrue,
    );
    expect(
      pin.artifacts.any((file) => file.relativePath.contains('ttsfrd')),
      isFalse,
    );
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'apache-2.0');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(pin.licenseEvidence.termsSha256, _licenseSha);
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://raw.githubusercontent.com/FunAudioLLM/CosyVoice/'
      '074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc/LICENSE',
    );
    expect(pin.sourceRevisionNote, contains(_rev));
    expect(pin.sourceRevisionNote, contains('sample_rate is 24000'));
    expect(pin.sourceRevisionNote, contains('not included'));
    expect(officialStudioPackPins[packCosyvoice20p5b], same(pin));
    expect(officialStudioPackPins[packWhisperBase], officialWhisperBasePin);
    expect(
      officialStudioPackPins[packDemucsHtdemucs],
      officialDemucsHtdemucsPin,
    );
    expect(
      officialStudioPackPins[packRealesrganX4plus],
      officialRealesrganX4plusPin,
    );
    expect(officialStudioPackPins[packKokoro82m], officialKokoro82mPin);
    expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
    expect(pin.toManifest().payloadKind, 'official-snapshot');
  });

  test('official cosyvoice pin does not invent rnnoise, a new SCUNet id, ttsfrd, CosyVoice3 install, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialStudioPackPins.containsKey(packCosyvoice30p5b2512), isFalse);
    expect(officialStudioPackPins.containsKey(packOpenvoiceV2), isFalse);
    expect(officialCosyvoice20p5bPin.licenseEvidence.grantRef, isNull);
    expect(officialCosyvoice20p5bPin.licenseEvidence.status, 'unknown');
    expect(
      officialCosyvoice20p5bPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
    );
    for (final artifact in officialCosyvoice20p5bPin.artifacts) {
      expect(
        artifact.payloadKind,
        isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
      );
      expect(artifact.relativePath, isNot(contains('ttsfrd')));
    }
  });

  test(
    'shared module installs a tiny official snapshot and verifies each file',
    () async {
      const packId = 'test-snapshot@1.0.0';
      const version = '1.0.0';
      final files = <String, List<int>>{
        'cosyvoice2.yaml': [1, 2, 3, 4],
        'weights/llm.pt': [5, 6, 7, 8, 9],
      };
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((request) async {
        final name = request.uri.path.substring(1);
        final payload = files[name];
        final range = request.headers.value(HttpHeaders.rangeHeader);
        if (payload == null || range == null || !range.startsWith('bytes=')) {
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

      final artifacts = [
        for (final entry in files.entries)
          OfficialModelPackArtifact(
            payloadUrl: Uri.parse(
              'http://127.0.0.1:${server.port}/${entry.key}',
            ),
            relativePath: entry.key,
            sizeBytes: entry.value.length,
            digestSha256: sha256Hex(entry.value),
            payloadKind: entry.key.endsWith('.pt') ? 'torch-pth' : 'opaque',
          ),
      ];
      final pin = OfficialModelPackPin(
        packId: packId,
        version: version,
        payloadUrl: Uri.parse('http://127.0.0.1:${server.port}/snapshot'),
        filename: 'CosyVoice2-0.5B',
        sizeBytes: officialSnapshotSize(artifacts),
        digestSha256: officialSnapshotCatalogDigest(artifacts),
        payloadKind: 'official-snapshot',
        licenseEvidence: ModelLicenseEvidence(
          status: 'unknown',
          licenseId: 'apache-2.0',
        ),
        snapshotArtifacts: artifacts,
      );

      final dir = Directory.systemTemp.createTempSync('studio-cosyvoice-snap-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final transport = HttpRangeModelPackTransport();
      addTearDown(transport.close);
      final installer = ModelPackInstaller(
        store: FilesystemModelPackStore(dir, availableBytesOverride: 1 << 20),
        transport: transport,
        trustedSignatures: const {},
        officialPins: {packId: pin},
        chunkSize: 2,
      );
      final record = await installer.downloadAndInstallSnapshot(pin);
      expect(record.installed, isTrue);
      expect(record.licenseStatus, 'unknown');
      expect(record.grantRef, isNull);
      expect(record.digestSha256, pin.digestSha256);
      expect(record.artifactPath, isNotNull);
      final root = Directory(record.artifactPath!);
      expect(root.existsSync(), isTrue);
      expect(root.path, endsWith('/versions/$version'));
      expect(
        File('${root.path}/cosyvoice2.yaml').readAsBytesSync(),
        files['cosyvoice2.yaml'],
      );
      expect(
        File('${root.path}/weights/llm.pt').readAsBytesSync(),
        files['weights/llm.pt'],
      );
      expect(installer.isInstalled(packId), isTrue);
      installer.uninstall(packId);
      expect(installer.isInstalled(packId), isFalse);
      expect(root.existsSync(), isFalse);
    },
  );
}
