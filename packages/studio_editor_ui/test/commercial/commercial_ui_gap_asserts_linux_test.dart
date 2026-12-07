import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// Phase 40 honest launch-gap asserts (ADR 0579 / t415u).
/// Documents known blockers without product fixes: marks not in
/// restoreProjectJson; separate-process reopen ≠ cold OS/app relaunch.
/// Does not mark I-010 / I-023 / 真机 / store / paid / Web encode complete.
void seedMedia(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-gap',
        sourceHash: '8' * 64,
        uri: 'fixture-gap.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-gap.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  test('gap: restoreProjectJson does not round-trip in/out marks (honest)', () {
    final s = DesktopWorkbenchSession();
    seedMedia(s);
    s.insertClip(assetId: 'p40-gap', label: 'gap');
    s.scrubTo(100000);
    s.inPointUs = 100000;
    s.outPointUs = 500000;
    expect(s.inPointUs, 100000);
    expect(s.outPointUs, 500000);

    final json = s.toProjectJson();
    expect(json.containsKey('inPointUs'), isFalse);
    expect(json.containsKey('outPointUs'), isFalse);
    // Marks must not hide inside nested maps either for this session surface.
    final encoded = jsonEncode(json);
    expect(encoded.contains('"inPointUs"'), isFalse);
    expect(encoded.contains('"outPointUs"'), isFalse);

    final reopened = DesktopWorkbenchSession();
    addTearDown(reopened.dispose);
    expect(reopened.restoreProjectJson(json), isTrue);
    expect(reopened.clips, isNotEmpty);
    expect(reopened.inPointUs, isNull);
    expect(reopened.outPointUs, isNull);
    s.dispose();
  });

  test(
    'gap: separate-process flutter reopen harness is Linux-only and ≠ cold OS',
    () {
      // Contract documented by commercial_ui_depth*_linux_test skip:
      // Process.run(flutter) is Linux-only; Windows must not reintroduce it.
      final depth = File(
        'test/commercial/commercial_ui_depth_linux_test.dart',
      );
      final depth4 = File(
        'test/commercial/commercial_ui_depth4_linux_test.dart',
      );
      final candidates = [
        depth,
        depth4,
        File(
          '/workspace/agent-foundation-20261125/packages/studio_editor_ui/test/commercial/commercial_ui_depth_linux_test.dart',
        ),
        File(
          '/workspace/agent-foundation-20261125/packages/studio_editor_ui/test/commercial/commercial_ui_depth4_linux_test.dart',
        ),
      ];
      final files = candidates.where((f) => f.existsSync()).toList();
      expect(files, isNotEmpty);
      final joined = files.map((f) => f.readAsStringSync()).join('\n');
      expect(joined, contains('Linux-only'));
      expect(joined, contains('not cold OS'));
      expect(
        joined.contains('skip: !Platform.isLinux'),
        isTrue,
        reason: 'Windows-unsafe Process.run(flutter) must stay gated',
      );
    },
  );

  test('gap: official launch blockers remain unmet in matrix policy', () {
    final candidates = [
      File('tools/3platform/phase40-commercial-coverage-matrix.json'),
      File('../../tools/3platform/phase40-commercial-coverage-matrix.json'),
      File(
        '/workspace/agent-foundation-20261125/tools/3platform/phase40-commercial-coverage-matrix.json',
      ),
    ];
    final file = candidates.firstWhere((f) => f.existsSync());
    final matrix =
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final policy = matrix['acceptancePolicy'] as Map<String, dynamic>;
    expect(policy['markI010Complete'], isFalse);
    expect(policy['markI023Complete'], isFalse);
    expect(policy['markRealDeviceComplete'], isFalse);
    expect(policy['markStorePaidComplete'], isFalse);
    expect(policy['emulatorEqualsRealDevice'], isFalse);
    expect(policy['webUnavailableEncodeIsSuccess'], isFalse);
    final feats = matrix['phaseFeatures'] as List;
    final planTap = feats
        .where((f) =>
            (f as Map)['linux'] == 'covered_commercial_e2e_ui_plan_tap')
        .length;
    expect(planTap, 8);
  });
}
