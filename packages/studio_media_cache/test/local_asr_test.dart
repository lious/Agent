import 'dart:io';

import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_media_cache/local_asr.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

void main() {
  test('UnavailableLocalAsrTranscriber never invents words', () async {
    const t = UnavailableLocalAsrTranscriber();
    expect(t.supportsLocalInference, isFalse);
    final r = await t.transcribe(
      const AsrTranscriptionRequest(mediaPath: '/tmp/missing.wav'),
    );
    expect(r.status, LocalAsrStatus.unavailable);
    expect(r.errorCode, LocalAsrCodes.unavailableOnWeb);
    expect(r.words, isEmpty);
    expect(r.capabilityNote, contains('Web'));
  });

  test('toWordLevelCaptionBinding builds 6.02-compatible binding', () {
    final result = AsrTranscriptionResult(
      status: LocalAsrStatus.ok,
      model: 'tiny.en',
      language: 'en',
      durationMs: 2000,
      words: const [
        AsrWordToken(text: 'hello', startMs: 0, endMs: 400),
        AsrWordToken(text: 'world', startMs: 400, endMs: 900),
      ],
    );
    final binding = toWordLevelCaptionBinding(result, captionId: 'asr-primary');
    expect(binding.captions, hasLength(1));
    expect(binding.captions.first.words.map((w) => w.text).toList(), [
      'hello',
      'world',
    ]);
    final edited = const doc.TextBasedEditEngine().deleteWords(
      binding: binding,
      selection: [
        doc.WordDeletionSpec.index(captionId: 'asr-primary', wordIndex: 0),
      ],
    );
    expect(edited.status, doc.TextBasedEditStatus.applied);
    expect(edited.captions.first.words.single.text, 'world');
    expect(edited.intervals, isNotEmpty);
    expect(edited.canonicalHash, isNotEmpty);
  });

  test('missing audio returns honest ASR_AUDIO_MISSING', () async {
    final t = LocalWhisperAsrTranscriber(
      scriptPath:
          '/workspace/agent-foundation-20261125/tools/local_asr/transcribe_words.py',
    );
    final r = await t.transcribe(
      const AsrTranscriptionRequest(mediaPath: '/tmp/definitely-missing-asr.wav'),
    );
    expect(r.status, LocalAsrStatus.failed);
    expect(r.errorCode, LocalAsrCodes.audioMissing);
    expect(r.words, isEmpty);
  });

  test(
    'real Whisper E2E: espeak WAV → word timestamps → 6.02 deleteWords',
    () async {
      final tmp = await Directory.systemTemp.createTemp('studio-asr-e2e-');
      addTearDown(() => tmp.delete(recursive: true));
      final wav = File('${tmp.path}/phrase.wav');
      final espeak = await Process.run('espeak-ng', [
        '-w',
        wav.path,
        '-s',
        '130',
        'hello world studio video editor',
      ]);
      expect(espeak.exitCode, 0, reason: espeak.stderr);
      expect(await wav.exists(), isTrue);

      final t = LocalWhisperAsrTranscriber(
        scriptPath:
            '/workspace/agent-foundation-20261125/tools/local_asr/transcribe_words.py',
        python: '/workspace/venv-asr/bin/python',
      );
      final r = await t.transcribe(
        AsrTranscriptionRequest(
          mediaPath: wav.path,
          modelDir: '/workspace/models/whisper',
          modelName: 'tiny.en',
          language: 'en',
        ),
      );
      expect(r.status, LocalAsrStatus.ok, reason: '${r.errorCode} ${r.errorMessage}');
      expect(r.backend, 'faster-whisper');
      expect(r.model, 'tiny.en');
      expect(r.words, isNotEmpty);
      expect(r.elapsedMs, greaterThan(0));
      // monotonic starts
      for (var i = 1; i < r.words.length; i++) {
        expect(r.words[i].startMs, greaterThanOrEqualTo(r.words[i - 1].startMs));
      }

      final binding = toWordLevelCaptionBinding(r, captionId: 'asr-primary');
      expect(binding.captions.first.words, isNotEmpty);
      final deleteIndex = binding.captions.first.words.length > 1 ? 1 : 0;
      final edited = const doc.TextBasedEditEngine().deleteWords(
        binding: binding,
        selection: [
          doc.WordDeletionSpec.index(
            captionId: 'asr-primary',
            wordIndex: deleteIndex,
          ),
        ],
      );
      expect(edited.status, doc.TextBasedEditStatus.applied);
      expect(edited.intervals, isNotEmpty);
      expect(edited.canonicalHash, isNotEmpty);
      // Undo hash round-trip is covered by engine tests; ensure leftover shorter.
      expect(
        edited.captions.first.words.length,
        binding.captions.first.words.length - 1,
      );

      // Print for ADR evidence (visible in test output).
      // ignore: avoid_print
      print(
        'WHISPER_E2E words=${r.words.map((w) => w.text).toList()} '
        'elapsedMs=${r.elapsedMs} durationMs=${r.durationMs}',
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
