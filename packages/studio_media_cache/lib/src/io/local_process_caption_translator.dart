import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_document/studio_document.dart' as doc;

/// Desktop-only Argos Translate caption translator. Not exported from Web-safe lib.
final class LocalProcessCaptionTranslator
    implements doc.LocalCaptionTranslator {
  LocalProcessCaptionTranslator({
    this.python = '/workspace/venv-translate/bin/python',
    this.scriptPath,
    this.defaultModelDir = '/workspace/models/translate',
    this.timeout = const Duration(minutes: 5),
  });

  final String python;
  final String? scriptPath;
  final String defaultModelDir;
  final Duration timeout;

  @override
  bool get isAvailable => true;

  @override
  bool get performsModelInference => true;

  @override
  String get engine => 'argostranslate';

  @override
  String get capabilityNote =>
      '桌面端本地 Argos Translate（CTranslate2）；模型在仓库外 /workspace/models/translate';

  String get _resolvedScript {
    if (scriptPath != null) return scriptPath!;
    final candidates = <String>[
      '${Directory.current.path}/tools/local_translate/translate_captions.py',
      '${Directory.current.path}/../../tools/local_translate/translate_captions.py',
      '/workspace/agent-foundation-20261125/tools/local_translate/translate_captions.py',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return candidates.first;
  }

  @override
  Future<doc.CaptionTranslationResult> translate(
    doc.CaptionTranslationRequest request,
  ) async {
    final script = File(_resolvedScript);
    final py = File(python);
    if (!await script.exists() || !await py.exists()) {
      return doc.CaptionTranslationResult.unavailable(
        sourceLang: request.sourceLang,
        targetLang: request.targetLang,
        segments: request.segments,
        code: doc.CaptionTranslateCodes.runtimeUnavailable,
        message:
            'caption translate runner missing (python=$python script=${script.path})',
        engine: engine,
      );
    }

    final tmp = await Directory.systemTemp.createTemp('studio-caption-tr-');
    final input = File('${tmp.path}/request.json');
    final output = File('${tmp.path}/result.json');
    await input.writeAsString(jsonEncode(request.toJson()));
    final args = <String>[
      script.path,
      '--input',
      input.path,
      '--output',
      output.path,
      '--source-lang',
      request.sourceLang,
      '--target-lang',
      request.targetLang,
      '--model-dir',
      defaultModelDir,
      if (request.modelId.isNotEmpty) ...['--model-id', request.modelId],
      '--engine',
      engine,
    ];

    try {
      final result = await Process.run(python, args).timeout(timeout);
      if (await output.exists()) {
        final raw = jsonDecode(await output.readAsString());
        if (raw is Map) {
          return doc.CaptionTranslationResult.fromJson(
            raw.cast<Object?, Object?>(),
          );
        }
      }
      final stdout = (result.stdout is String)
          ? result.stdout as String
          : utf8.decode(result.stdout as List<int>, allowMalformed: true);
      final stderr = (result.stderr is String)
          ? result.stderr as String
          : utf8.decode(result.stderr as List<int>, allowMalformed: true);
      final lines = stdout
          .trim()
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.isNotEmpty) {
        try {
          final raw = jsonDecode(lines.last);
          if (raw is Map) {
            return doc.CaptionTranslationResult.fromJson(
              raw.cast<Object?, Object?>(),
            );
          }
        } catch (_) {}
      }
      return doc.CaptionTranslationResult.unavailable(
        sourceLang: request.sourceLang,
        targetLang: request.targetLang,
        segments: request.segments,
        code: doc.CaptionTranslateCodes.processFailed,
        message:
            'caption translate produced no report; exit=${result.exitCode} '
            'stderr=${stderr.trim()}',
        engine: engine,
      );
    } on TimeoutException {
      return doc.CaptionTranslationResult.unavailable(
        sourceLang: request.sourceLang,
        targetLang: request.targetLang,
        segments: request.segments,
        code: doc.CaptionTranslateCodes.runtimeUnavailable,
        message: 'caption translate timed out after ${timeout.inSeconds}s',
        engine: engine,
      );
    } on ProcessException catch (e) {
      return doc.CaptionTranslationResult.unavailable(
        sourceLang: request.sourceLang,
        targetLang: request.targetLang,
        segments: request.segments,
        code: doc.CaptionTranslateCodes.runtimeUnavailable,
        message: 'failed to spawn caption translate runner: $e',
        engine: engine,
      );
    } on FormatException catch (e) {
      return doc.CaptionTranslationResult.unavailable(
        sourceLang: request.sourceLang,
        targetLang: request.targetLang,
        segments: request.segments,
        code: doc.CaptionTranslateCodes.invalidReport,
        message: 'invalid caption translate JSON: $e',
        engine: engine,
      );
    } finally {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    }
  }
}
