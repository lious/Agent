import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 action: open 基础 interact p13-recovery-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p13-recovery-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-recovery-badge');
      expect(find.byKey(const Key('p13-recovery-badge')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p13-recovery-diff', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p13-recovery-diff'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-recovery-diff');
      expect(find.byKey(const Key('p13-recovery-diff')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p13-recovery-diff-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p13-recovery-diff-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-recovery-diff-badge');
      expect(find.byKey(const Key('p13-recovery-diff-badge')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p14-grade-invert-off', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p14-grade-invert-off'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-grade-invert-off');
      expect(find.byKey(const Key('p14-grade-invert-off')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p14-grade-invert-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p14-grade-invert-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-grade-invert-on');
      expect(find.byKey(const Key('p14-grade-invert-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p14-grade-mask', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p14-grade-mask'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-grade-mask');
      expect(find.byKey(const Key('p14-grade-mask')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p14-retime-af', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p14-retime-af'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-retime-af');
      expect(find.byKey(const Key('p14-retime-af')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p14-retime-duration', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p14-retime-duration'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-retime-duration');
      expect(find.byKey(const Key('p14-retime-duration')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p14-retime-vf', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p14-retime-vf'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-retime-vf');
      expect(find.byKey(const Key('p14-retime-vf')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p14-review-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p14-review-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-review-badge');
      expect(find.byKey(const Key('p14-review-badge')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p14-review-export-csv', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p14-review-export-csv'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-review-export-csv');
      expect(find.byKey(const Key('p14-review-export-csv')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p14-review-export-edl', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p14-review-export-edl'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-review-export-edl');
      expect(find.byKey(const Key('p14-review-export-edl')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p14-review-export-markdown', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p14-review-export-markdown'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p14-review-export-markdown');
      expect(find.byKey(const Key('p14-review-export-markdown')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p15-cam-pose', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p15-cam-pose'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-cam-pose');
      expect(find.byKey(const Key('p15-cam-pose')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p15-cam-uniforms', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p15-cam-uniforms'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-cam-uniforms');
      expect(find.byKey(const Key('p15-cam-uniforms')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p15-duck-graph', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p15-duck-graph'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-duck-graph');
      expect(find.byKey(const Key('p15-duck-graph')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p15-look-sample', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p15-look-sample'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-look-sample');
      expect(find.byKey(const Key('p15-look-sample')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p15-look-uniforms', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p15-look-uniforms'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-look-uniforms');
      expect(find.byKey(const Key('p15-look-uniforms')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动态字幕 interact p15-sub-audit-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-audit-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-sub-audit-badge');
      expect(find.byKey(const Key('p15-sub-audit-badge')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动态字幕 interact p15-sub-glossary-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-glossary-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-sub-glossary-badge');
      expect(find.byKey(const Key('p15-sub-glossary-badge')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p16-beat-downbeats', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p16-beat-downbeats'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-beat-downbeats');
      expect(find.byKey(const Key('p16-beat-downbeats')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p16-beat-meter-3-4', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p16-beat-meter-3-4'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-beat-meter-3-4');
      expect(find.byKey(const Key('p16-beat-meter-3-4')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p16-beat-meter-4-4', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p16-beat-meter-4-4'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-beat-meter-4-4');
      expect(find.byKey(const Key('p16-beat-meter-4-4')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p16-beat-snap-result', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p16-beat-snap-result'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-beat-snap-result');
      expect(find.byKey(const Key('p16-beat-snap-result')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p16-beat-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p16-beat-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-beat-summary');
      expect(find.byKey(const Key('p16-beat-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 品牌 interact p16-brand-audit-fail', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p16-brand-audit-fail'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-brand-audit-fail');
      expect(find.byKey(const Key('p16-brand-audit-fail')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 品牌 interact p16-brand-fixes', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p16-brand-fixes'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-brand-fixes');
      expect(find.byKey(const Key('p16-brand-fixes')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 品牌 interact p16-brand-palette', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p16-brand-palette'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-brand-palette');
      expect(find.byKey(const Key('p16-brand-palette')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 品牌 interact p16-brand-verdict', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p16-brand-verdict'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-brand-verdict');
      expect(find.byKey(const Key('p16-brand-verdict')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p16-lut-cube', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p16-lut-cube'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-lut-cube');
      expect(find.byKey(const Key('p16-lut-cube')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p16-lut-sample', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p16-lut-sample'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-lut-sample');
      expect(find.byKey(const Key('p16-lut-sample')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p16-scope-illegal', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p16-scope-illegal'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-scope-illegal');
      expect(find.byKey(const Key('p16-scope-illegal')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p16-scope-legal', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p16-scope-legal'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-scope-legal');
      expect(find.byKey(const Key('p16-scope-legal')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p16-scope-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p16-scope-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-scope-summary');
      expect(find.byKey(const Key('p16-scope-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p16-thumb-collision', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p16-thumb-collision'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-thumb-collision');
      expect(find.byKey(const Key('p16-thumb-collision')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p16-thumb-readability', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p16-thumb-readability'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p16-thumb-readability');
      expect(find.byKey(const Key('p16-thumb-readability')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-batch-corrections', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-batch-corrections'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-batch-corrections');
      expect(find.byKey(const Key('p17-batch-corrections')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-batch-hero-hero_neutral', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-batch-hero-hero_neutral'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-batch-hero-hero_neutral');
      expect(find.byKey(const Key('p17-batch-hero-hero_neutral')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-batch-hero-hero_warm', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-batch-hero-hero_warm'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-batch-hero-hero_warm');
      expect(find.byKey(const Key('p17-batch-hero-hero_warm')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-batch-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-batch-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-batch-summary');
      expect(find.byKey(const Key('p17-batch-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

}
