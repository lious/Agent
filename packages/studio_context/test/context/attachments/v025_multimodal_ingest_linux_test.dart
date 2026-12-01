import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_context/studio_context.dart';
import 'package:test/test.dart';

ExtractedFact fact({
  required String id,
  required String sourceId,
  required String lane,
  required EvidenceRef evidence,
  String text = 'ALPHA-7259',
}) {
  return ExtractedFact(
    id: id,
    text: text,
    sourceId: sourceId,
    lane: lane,
    evidence: evidence,
    contentHash: 'hash-$sourceId',
  );
}

void main() {
  test('valid evidence refs accept page, bbox, or PTS; invalid refs are refused', () {
    final page = EvidenceRef(page: 1, startByte: 0, endByte: 12);
    final box = EvidenceRef(bbox: [0.1, 0.1, 0.2, 0.05], page: 1);
    final pts = EvidenceRef(ptsMs: 1200);
    expect(page.isValid, isTrue);
    expect(box.isValid, isTrue);
    expect(pts.isValid, isTrue);
    expect(
      () => EvidenceRef(page: 0),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ID')),
    );
    expect(
      () => EvidenceRef(bbox: [0, 0, 0, 0.1]),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => EvidenceRef(bbox: [0.9, 0.9, 0.2, 0.2]),
      throwsA(isA<StudioException>()),
    );
    expect(EvidenceRef.validate(ptsMs: -1), isFalse);
    expect(EvidenceRef.validate(), isFalse);
  });

  test('same-hash same-params parse executes at most once and paid parse stays 0', () {
    final runner = MultimodalIngestLinuxRunner();
    final facts = [
      fact(
        id: 'f-pdf',
        sourceId: 'doc-1',
        lane: 'pdf',
        evidence: EvidenceRef(page: 1, bbox: [0.1, 0.1, 0.4, 0.05]),
      ),
    ];
    const content = 'content-a';
    const params = 'params-a';
    final first = runner.parse(
      contentHash: content,
      paramsHash: params,
      facts: facts,
    );
    final second = runner.parse(
      contentHash: content,
      paramsHash: params,
      facts: facts,
    );
    expect(first.parseExecuteCountForKey, 1);
    expect(second.parseExecuteCountForKey, 1);
    expect(runner.parseExecuteCount, 1);
    expect(runner.parseExecuteCountFor(first.key), 1);
    expect(runner.sameHashSameParamsPaidParseCount(first.key), 0);
    expect(first.paidParseCountForKey, lessThanOrEqualTo(1));
    expect(second.paidParseCountForKey, 0);
    expect(runner.paidApiSpendUsd, 0);
    expect(runner.networkRequestCount, 0);
    expect(identical(first, second), isTrue);
  });

  test('deleting a source drops its facts to zero hits', () {
    final runner = MultimodalIngestLinuxRunner();
    runner.parse(
      contentHash: 'c1',
      paramsHash: 'p1',
      facts: [
        fact(
          id: 'f-text',
          sourceId: 'src-a',
          lane: 'text',
          text: 'WILLOW-1188',
          evidence: EvidenceRef(page: 1, startByte: 0, endByte: 11),
        ),
        fact(
          id: 'f-asr',
          sourceId: 'src-b',
          lane: 'asr',
          text: 'NORTH GATE',
          evidence: EvidenceRef(ptsMs: 400),
        ),
      ],
    );
    expect(runner.hitCount(sourceId: 'src-a'), 1);
    expect(runner.hitCount(textContains: 'WILLOW-1188'), 1);
    runner.deleteSource('src-a');
    expect(runner.hitCount(sourceId: 'src-a'), 0);
    expect(runner.hitCount(textContains: 'WILLOW-1188'), 0);
    expect(runner.hitCount(sourceId: 'src-b'), 1);
  });

  test('does not claim VL visual inference or full motion coverage; unmet V-025 is not auto-accepted', () {
    final runner = MultimodalIngestLinuxRunner();
    expect(runner.vlVisualInferenceClaimed, isFalse);
    expect(runner.fullMotionCoverageClaimed, isFalse);
    expect(runner.paidCloudAutoPromoted, isFalse);
    expect(officialV025ProbePath, 'tools/spikes/multimodal/run_probe.py');
    expect(
      () => runner.autoAccept(v025Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V025_GATE_UNMET'),
      ),
    );
  });

  test('evidenceRefValidRate is 1.0 when every fact carries a valid page, bbox, or PTS', () {
    final runner = MultimodalIngestLinuxRunner();
    final facts = [
      fact(
        id: 'f1',
        sourceId: 's1',
        lane: 'pdf',
        evidence: EvidenceRef(page: 2, bbox: [0.05, 0.08, 0.4, 0.04]),
      ),
      fact(
        id: 'f2',
        sourceId: 's2',
        lane: 'asr',
        evidence: EvidenceRef(ptsMs: 0),
      ),
    ];
    expect(runner.evidenceRefValidRate(facts), 1.0);
  });
}
