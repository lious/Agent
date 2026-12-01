import 'package:studio_contracts/studio_contracts.dart';

import 'hashing.dart';

/// Linux V-025 multimodal ingest coordinator. This is an objective
/// evidence, dedupe, and deletion helper for the already-planned
/// local OCR / PDF / ASR probe. It does not claim official VL visual
/// inference, does not claim that sampled keyframes cover complete
/// motion, and does not open a paid parse API.
const officialV025ProbePath = 'tools/spikes/multimodal/run_probe.py';
const officialWhisperRunner =
    '/workspace/toolchains/whisper.cpp/build/bin/studio-whisper-run';
const officialWhisperModel =
    '/workspace/studio-model-packs/whisper-base@1.0.0/versions/1.0.0/ggml-base.bin';
const officialV025RemainingAcceptance =
    '已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。';

final class EvidenceRef {
  EvidenceRef({this.page, this.bbox, this.ptsMs, this.startByte, this.endByte}) {
    if (!isValid) {
      throw const StudioException('INVALID_ID', 'evidence-ref');
    }
  }

  final int? page, ptsMs, startByte, endByte;
  final List<num>? bbox;

  bool get isValid => validate(page: page, bbox: bbox, ptsMs: ptsMs, startByte: startByte, endByte: endByte);

  static bool validate({
    int? page,
    List<num>? bbox,
    int? ptsMs,
    int? startByte,
    int? endByte,
  }) {
    final hasPage = page != null && page >= 1;
    final hasPts = ptsMs != null && ptsMs >= 0;
    final hasSpan = startByte != null && endByte != null && endByte >= startByte && startByte >= 0;
    var hasBox = false;
    if (bbox != null) {
      if (bbox.length != 4) return false;
      final x = bbox[0], y = bbox[1], w = bbox[2], h = bbox[3];
      if (w <= 0 || h <= 0 || x < 0 || y < 0 || x + w > 1 || y + h > 1) {
        return false;
      }
      hasBox = true;
    }
    return hasPage || hasPts || hasBox || hasSpan;
  }

  Map<String, Object?> toJson() => {
    'page': page,
    'bbox': bbox,
    'ptsMs': ptsMs,
    'startByte': startByte,
    'endByte': endByte,
  };
}

final class ExtractedFact {
  ExtractedFact({
    required this.id,
    required this.text,
    required this.sourceId,
    required this.lane,
    required this.evidence,
    this.contentHash,
  }) {
    requireId(id);
    requireId(sourceId);
  }

  final String id, text, sourceId, lane;
  final String? contentHash;
  final EvidenceRef evidence;

  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'sourceId': sourceId,
    'lane': lane,
    'contentHash': contentHash,
    'evidence': evidence.toJson(),
  };
}

final class ParseKey {
  ParseKey({required this.contentHash, required this.paramsHash});
  final String contentHash, paramsHash;
  @override
  String toString() => '$contentHash::$paramsHash';
}

final class ParseResult {
  ParseResult({
    required this.key,
    required this.facts,
    required this.parseExecuteCountForKey,
    required this.paidParseCountForKey,
  });

  final ParseKey key;
  final List<ExtractedFact> facts;
  final int parseExecuteCountForKey, paidParseCountForKey;
}

/// In-memory fact index with same-hash / same-params dedupe and
/// post-delete zero-hit. Paid parse spend stays zero.
final class MultimodalIngestLinuxRunner {
  final Map<String, List<ExtractedFact>> _bySource = {};
  final Map<String, ParseResult> _byParseKey = {};
  final Map<String, int> _executeCount = {};
  int networkRequestCount = 0;
  int paidApiSpendUsd = 0;
  int parseExecuteCount = 0;

  bool get vlVisualInferenceClaimed => false;
  bool get fullMotionCoverageClaimed => false;
  bool get paidCloudAutoPromoted => false;

  /// Paid parses for the same (contentHash, paramsHash). Always 0
  /// because this runner never opens a paid API; the official clause
  /// still requires the count stay <= 1.
  int sameHashSameParamsPaidParseCount(ParseKey key) {
    final cached = _byParseKey[key.toString()];
    return cached?.paidParseCountForKey ?? 0;
  }

  int parseExecuteCountFor(ParseKey key) => _executeCount[key.toString()] ?? 0;

  List<ExtractedFact> query({String? sourceId, String? textContains}) {
    final all = sourceId == null
        ? _bySource.values.expand((e) => e)
        : (_bySource[sourceId] ?? const <ExtractedFact>[]);
    if (textContains == null || textContains.isEmpty) {
      return List.unmodifiable(all);
    }
    final needle = textContains.toUpperCase();
    return [
      for (final fact in all)
        if (fact.text.toUpperCase().contains(needle)) fact,
    ];
  }

  int hitCount({String? sourceId, String? textContains}) =>
      query(sourceId: sourceId, textContains: textContains).length;

  /// Executes a local parse at most once per (contentHash, paramsHash).
  /// A second call reuses the first result and does not increment paid
  /// parse count. Facts must already carry valid evidence refs.
  ParseResult parse({
    required String contentHash,
    required String paramsHash,
    required List<ExtractedFact> facts,
  }) {
    if (contentHash.isEmpty || paramsHash.isEmpty) {
      throw const StudioException('INVALID_ID', 'parse-key');
    }
    final key = ParseKey(contentHash: contentHash, paramsHash: paramsHash);
    final token = key.toString();
    final cached = _byParseKey[token];
    if (cached != null) {
      return cached;
    }
    for (final fact in facts) {
      if (!fact.evidence.isValid) {
        throw const StudioException('INVALID_ID', 'evidence-ref');
      }
    }
    parseExecuteCount++;
    _executeCount[token] = (_executeCount[token] ?? 0) + 1;
    for (final fact in facts) {
      _bySource.putIfAbsent(fact.sourceId, () => []).add(fact);
    }
    final result = ParseResult(
      key: key,
      facts: List.unmodifiable(facts),
      parseExecuteCountForKey: _executeCount[token]!,
      paidParseCountForKey: 0,
    );
    _byParseKey[token] = result;
    return result;
  }

  /// Deletes a source asset and drops its facts. Subsequent queries
  /// for that source must return 0 hits.
  void deleteSource(String sourceId) {
    requireId(sourceId);
    _bySource.remove(sourceId);
  }

  double evidenceRefValidRate(List<ExtractedFact> facts) {
    if (facts.isEmpty) return 0;
    final valid = facts.where((f) => f.evidence.isValid).length;
    return valid / facts.length;
  }

  /// V-025 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v025Met}) {
    if (!v025Met) {
      throw const StudioException('V025_GATE_UNMET', 'autoAccept');
    }
  }

  static String paramsHashFor(Map<String, Object?> params) =>
      fingerprintJson(params);

  static String contentHashFor(List<int> bytes) => fingerprint(bytes);
}
