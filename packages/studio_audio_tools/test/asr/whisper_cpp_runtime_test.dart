import 'dart:io';

import 'package:studio_audio_tools/studio_audio_tools.dart';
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

ModelPackInstaller installerAt(Directory root) {
  return ModelPackInstaller(
    store: FilesystemModelPackStore(root),
    transport: MemoryModelPackTransport(const []),
    trustedSignatures: const {},
    officialPins: officialStudioPackPins,
  );
}

void plantCorruptWhisper(Directory root) {
  final version = Directory(
    '${root.path}/whisper-base@1.0.0/versions/1.0.0',
  )..createSync(recursive: true);
  File('${version.path}/ggml-base.bin').writeAsBytesSync([1, 2, 3, 4]);
  File('${version.path}/manifest.json').writeAsStringSync(
    '{"packId":"whisper-base@1.0.0","version":"1.0.0",'
    '"digestSha256":"${officialWhisperBasePin.digestSha256}",'
    '"sizeBytes":4,"filename":"ggml-base.bin","verifyKind":"upstreamDigest",'
    '"licenseStatus":"unknown"}',
  );
  File('${root.path}/whisper-base@1.0.0/current').writeAsStringSync('1.0.0');
  File('${root.path}/whisper-base@1.0.0/versions.json').writeAsStringSync('["1.0.0"]');
}

void writeSilenceWav(File file, {int seconds = 1}) {
  final pcm = List<double>.filled(asrSampleRate * seconds, 0);
  file.writeAsBytesSync(_wav16k(pcm));
}

List<int> _wav16k(List<double> pcm) {
  final samples = List<int>.filled(pcm.length * 2, 0);
  for (var i = 0; i < pcm.length; i++) {
    final sample = (pcm[i] * 32767.0).round().clamp(-32768, 32767);
    samples[i * 2] = sample & 0xff;
    samples[i * 2 + 1] = (sample >> 8) & 0xff;
  }
  final payload = samples;
  final header = List<int>.filled(44, 0);
  void u32(int o, int v) {
    header[o] = v & 0xff;
    header[o + 1] = (v >> 8) & 0xff;
    header[o + 2] = (v >> 16) & 0xff;
    header[o + 3] = (v >> 24) & 0xff;
  }

  void u16(int o, int v) {
    header[o] = v & 0xff;
    header[o + 1] = (v >> 8) & 0xff;
  }

  // RIFF/WAVE
  header[0] = 0x52;
  header[1] = 0x49;
  header[2] = 0x46;
  header[3] = 0x46;
  u32(4, 36 + payload.length);
  header[8] = 0x57;
  header[9] = 0x41;
  header[10] = 0x56;
  header[11] = 0x45;
  header[12] = 0x66;
  header[13] = 0x6d;
  header[14] = 0x74;
  header[15] = 0x20;
  u32(16, 16);
  u16(20, 1);
  u16(22, 1);
  u32(24, asrSampleRate);
  u32(28, asrSampleRate * 2);
  u16(32, 2);
  u16(34, 16);
  header[36] = 0x64;
  header[37] = 0x61;
  header[38] = 0x74;
  header[39] = 0x61;
  u32(40, payload.length);
  return [...header, ...payload];
}

void main() {
  test('30s window and 29s hop stay the official s8r constants', () {
    expect(asrSampleRate, 16000);
    expect(asrWindowSamples, 30 * 16000);
    expect(asrHopSamples, 29 * 16000);
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('whisper-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = WhisperCppLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-whisper-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    runtime.modelInstall.assertManualEditAllowed();
    expect(
      () => runtime.resolveOfficialModelPath(),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', modelNotInstalled)
            .having((e) => e.path, 'path', packWhisperBase),
      ),
    );
    expect(
      () => runtime.proposeFromWav(
        sourceRef: 'audio-cloud',
        wavPath: '/tmp/none.wav',
        requestCloudAsr: true,
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'TOOL_NOT_ALLOWED'),
      ),
    );
    expect(
      () => runtime.proposeFromWav(
        sourceRef: 'audio-diarize',
        wavPath: '/tmp/none.wav',
        requestDiarization: true,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        ),
      ),
    );
  });

  test('missing Linux whisper.cpp runner is MODEL_ABI_UNVERIFIED when the pack is present', () async {
    final runtime = WhisperCppLinuxRuntime(
      runnerPath: '/tmp/studio-whisper-run-does-not-exist',
      allowRedownload: false,
    );
    if (runtime.modelInstall.installedPath(packWhisperBase) == null) {
      return;
    }
    final wav = File('${Directory.systemTemp.path}/studio-asr-silence.wav');
    writeSilenceWav(wav);
    await expectLater(
      runtime.transcribeWav(wav.path),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', modelAbiUnverified),
      ),
    );
    runtime.modelInstall.assertManualEditAllowed();
  });

  test('digest mismatch without redownload is MODEL_PACK_BAD_SIGNATURE', () async {
    final root = Directory.systemTemp.createTempSync('whisper-bad-digest-');
    addTearDown(() => root.deleteSync(recursive: true));
    plantCorruptWhisper(root);
    final runtime = WhisperCppLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-whisper-run-does-not-exist',
      allowRedownload: false,
    );
    await expectLater(
      runtime.resolveOfficialModelPath(),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', modelPackBadSignature)
            .having((e) => e.path, 'path', 'digest'),
      ),
    );
  });

  test('Linux runner loads the installed official pack and does not auto-accept silence', () async {
    final runtime = WhisperCppLinuxRuntime(allowRedownload: false);
    if (runtime.resolveRunnerPath() == null) {
      markTestSkipped('official Linux studio-whisper-run is not built on this host');
      return;
    }
    if (runtime.modelInstall.installedPath(packWhisperBase) == null) {
      markTestSkipped('whisper-base@1.0.0 is not installed on this host');
      return;
    }
    final silence = File(
      '${Directory.systemTemp.path}/studio-asr-runtime-silence.wav',
    );
    writeSilenceWav(silence, seconds: 2);
    final silent = await runtime.transcribeWav(silence.path, language: 'auto');
    expect(silent.realInferenceClaimed, isTrue);
    expect(silent.cloudAsrStarted, isFalse);
    expect(silent.diarizationEnabled, isFalse);
    expect(silent.mels, 80);
    expect(silent.multilingual, isTrue);
    expect(silent.modelType, 'base');
    expect(silent.modelSha256, officialWhisperBasePin.digestSha256);
    expect(silent.windows, isNotEmpty);
    expect(silent.windows.first.kind, 'silence');
    expect(silent.windows.first.suspectedHallucination, isTrue);
    expect(silent.windows.first.text, isEmpty);

    final proposal = await runtime.proposeFromWav(
      sourceRef: 'audio-silence',
      wavPath: silence.path,
    );
    expect(proposal.autoAccepted, isFalse);
    expect(proposal.cloudAsrStarted, isFalse);
    expect(proposal.documentWrites, 0);
    expect(proposal.cues.every((c) => c.suspectedHallucination), isTrue);
    expect(proposal.cues.every((c) => c.text.isEmpty), isTrue);
    expect(proposal.cues.every((c) => c.speakerId == null), isTrue);
    expect(
      () => TranscriptionJob(
        modelInstall: runtime.modelInstall,
      ).accept(proposal: proposal, expectedRevision: 1, autoAcceptHallucinations: true),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'HALLUCINATION_NOT_AUTO_ACCEPTED',
        ),
      ),
    );

    final jfk = File('/workspace/toolchains/whisper.cpp/samples/jfk.wav');
    if (jfk.existsSync()) {
      final spoken = await runtime.transcribeWav(jfk.path, language: 'en');
      expect(spoken.windows.first.kind, 'speech');
      expect(spoken.windows.first.suspectedHallucination, isFalse);
      expect(
        spoken.windows.first.text.toLowerCase(),
        contains('fellow americans'),
      );
      expect(spoken.windows.first.words, isNotEmpty);
      expect(spoken.windows.first.wordForcedAlignment, 'energy-islands');
      expect(spoken.windows.first.speechIslandCount, greaterThan(0));
      var previous = -1;
      for (final word in spoken.windows.first.words) {
        expect(word.t0Ms, greaterThanOrEqualTo(previous));
        expect(word.t1Ms, greaterThanOrEqualTo(word.t0Ms));
        previous = word.t0Ms;
      }
    }

    // Locked / hand-edited cues are still omitted.
    if (jfk.existsSync()) {
      final locked = await runtime.proposeFromWav(
        sourceRef: 'audio-jfk',
        wavPath: jfk.path,
        language: 'en',
        lockedCues: [
          LockedCue(
            id: 'cue-locked',
            text: 'manual line',
            startSample: 0,
            endSample: asrWindowSamples,
          ),
        ],
      );
      expect(locked.cues, isEmpty);
    }
  });
}
