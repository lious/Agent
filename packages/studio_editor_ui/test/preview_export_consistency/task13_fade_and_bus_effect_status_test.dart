import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Status evidence for design 4.8 fade / bus effectIds (no product code change).
///
/// Documents: bookendAfade is plan-only; no prepareProgramAudio reader;
/// bus effectIds stay empty from NLE adapter; export-clone edit list UI exists.
/// Does not claim preview=export.
void main() {
  test('planBookendAfade writes professionalData only; note says 未运行 FFmpeg',
      () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    expect(session.professional.bookendAfadePlan, isNull);
    session.professional.planBookendAfade();
    expect(session.professional.bookendAfadePlan, isNotNull);
    expect(
      session.professional.bookendAfadeNote,
      contains('音频书签淡化'),
    );
    final data = session.professional.data;
    expect(data['bookendAfade'], isA<Map>());
    final plan = data['bookendAfade'] as Map;
    expect(plan.containsKey('filterGraph'), isTrue);
    expect(plan.containsKey('preset'), isTrue);
    // status() overwrites editMessage with bookendAfadeNote; the
    // "未运行 FFmpeg" phrase is the commitProfessional message in source.
    final controllerSrc = File(
      'packages/studio_editor_ui/lib/professional_workbench_controller.dart',
    ).readAsStringSync();
    expect(
      controllerSrc.contains('已规划节目级音频书签淡化（未运行 FFmpeg）'),
      isTrue,
    );
    expect(session.editMessage, contains('音频书签淡化'));
  });

  test('SDK/document/media have zero readers of bookendAfade key', () {
    final roots = [
      'packages/studio_sdk/lib',
      'packages/studio_document/lib',
      'packages/studio_media/lib',
    ];
    final hits = <String>[];
    for (final root in roots) {
      for (final f in Directory(root).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final text = f.readAsStringSync();
        if (text.contains('bookendAfade')) {
          hits.add(f.path);
        }
      }
    }
    expect(
      hits,
      isEmpty,
      reason:
          'prepareProgramAudio / encode / media must not read bookendAfade; '
          'hits=$hits',
    );
  });

  test('NLE adapter seeds empty effectIds; no product bus-effect writer', () {
    final adapter = File(
      'packages/studio_editor_ui/lib/professional_nle_adapter.dart',
    ).readAsStringSync();
    expect(adapter.contains("'effectIds': []"), isTrue);
    final controller = File(
      'packages/studio_editor_ui/lib/professional_workbench_controller.dart',
    ).readAsStringSync();
    // Mix bus mute/solo/duck exist; no writer for audioBuses[].effectIds.
    expect(controller.contains('setBusMuted'), isTrue);
    // Product mix-bus UI mutes/solos/ducks only. Writing non-empty
    // audioBuses[].effectIds would trip AUDIO_EFFECT_NOT_IMPLEMENTED.
    expect(controller.contains('audioBuses'), isFalse);
    expect(
      File('packages/studio_document/lib/audio_bus.dart').readAsStringSync(),
      contains("AUDIO_EFFECT_NOT_IMPLEMENTED"),
    );
  });

  test('render-queue dialog exposes export-clone separate-edit list key', () {
    final panels = File(
      'packages/studio_editor_ui/lib/professional_workbench_panels.dart',
    ).readAsStringSync();
    expect(
      panels.contains("Key('pro-queue-export-clone-edit-list')"),
      isTrue,
    );
    final controller = File(
      'packages/studio_editor_ui/lib/professional_workbench_controller.dart',
    ).readAsStringSync();
    expect(
      controller.contains('exportCloneSeparateEditListText'),
      isTrue,
    );
  });

  test('inspector documents no automatic audio fade with wipe/dissolve', () {
    final inspector = File(
      'packages/studio_editor_ui/lib/studio_workbench_inspector.dart',
    ).readAsStringSync();
    // Adjacent string literals in source: "No automatic " + "audio fade..."
    expect(inspector.contains('No automatic '), isTrue);
    expect(inspector.contains('audio fade is added'), isTrue);
    expect(inspector.contains('luma wipe or dissolve'), isTrue);
  });
}
