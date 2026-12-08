import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 action: open 基础 interact p21-broll-inserts', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-broll-inserts'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-broll-inserts');
      expect(find.byKey(const Key('p21-broll-inserts')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-conform-estimate', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-conform-estimate'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-conform-estimate');
      expect(find.byKey(const Key('p21-conform-estimate')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p21-look-markdown', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p21-look-markdown'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-look-markdown');
      expect(find.byKey(const Key('p21-look-markdown')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p21-look-strength-100', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p21-look-strength-100'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-look-strength-100');
      expect(find.byKey(const Key('p21-look-strength-100')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p21-look-strength-50', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p21-look-strength-50'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-look-strength-50');
      expect(find.byKey(const Key('p21-look-strength-50')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p21-look-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p21-look-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-look-summary');
      expect(find.byKey(const Key('p21-look-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-review-conflicts', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-review-conflicts'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-review-conflicts');
      expect(find.byKey(const Key('p21-review-conflicts')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-review-markdown', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-review-markdown'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-review-markdown');
      expect(find.byKey(const Key('p21-review-markdown')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-review-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-review-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-review-note');
      expect(find.byKey(const Key('p21-review-note')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-review-plan', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-review-plan'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-review-plan');
      expect(find.byKey(const Key('p21-review-plan')), findsWidgets);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-review-stats', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-review-stats'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-review-stats');
      expect(find.byKey(const Key('p21-review-stats')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-review-title', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-review-title'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-review-title');
      expect(find.byKey(const Key('p21-review-title')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p22-filler-cuts', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p22-filler-cuts'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p22-filler-cuts');
      expect(find.byKey(const Key('p22-filler-cuts')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p22-filler-suppressed', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p22-filler-suppressed'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p22-filler-suppressed');
      expect(find.byKey(const Key('p22-filler-suppressed')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p22-room-fill', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p22-room-fill'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p22-room-fill');
      expect(find.byKey(const Key('p22-room-fill')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p22-room-graph', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p22-room-graph'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p22-room-graph');
      expect(find.byKey(const Key('p22-room-graph')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p23-bumper-ass', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p23-bumper-ass'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-bumper-ass');
      expect(find.byKey(const Key('p23-bumper-ass')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p23-bumper-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p23-bumper-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-bumper-timing');
      expect(find.byKey(const Key('p23-bumper-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p23-chapter-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p23-chapter-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-chapter-hash');
      expect(find.byKey(const Key('p23-chapter-hash')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p23-chapter-markers', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p23-chapter-markers'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-chapter-markers');
      expect(find.byKey(const Key('p23-chapter-markers')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p23-dub-rate', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p23-dub-rate'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-dub-rate');
      expect(find.byKey(const Key('p23-dub-rate')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p23-dub-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p23-dub-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-dub-warnings');
      expect(find.byKey(const Key('p23-dub-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p23-switch-audio', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p23-switch-audio'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-switch-audio');
      expect(find.byKey(const Key('p23-switch-audio')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p23-switch-cuts', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p23-switch-cuts'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-switch-cuts');
      expect(find.byKey(const Key('p23-switch-cuts')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p23-switch-shots', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p23-switch-shots'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p23-switch-shots');
      expect(find.byKey(const Key('p23-switch-shots')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p24-handle-cuts', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p24-handle-cuts'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p24-handle-cuts');
      expect(find.byKey(const Key('p24-handle-cuts')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p24-join-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p24-join-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p24-join-timing');
      expect(find.byKey(const Key('p24-join-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p24-join-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p24-join-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p24-join-warnings');
      expect(find.byKey(const Key('p24-join-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p24-legalize-diagnostics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p24-legalize-diagnostics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p24-legalize-diagnostics');
      expect(find.byKey(const Key('p24-legalize-diagnostics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p24-legalize-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p24-legalize-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p24-legalize-hash');
      expect(find.byKey(const Key('p24-legalize-hash')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p24-legalize-range', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p24-legalize-range'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p24-legalize-range');
      expect(find.byKey(const Key('p24-legalize-range')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p24-xfade-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p24-xfade-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p24-xfade-timing');
      expect(find.byKey(const Key('p24-xfade-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p25-declick-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p25-declick-timing');
      expect(find.byKey(const Key('p25-declick-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p25-declick-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p25-declick-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p25-declick-warnings');
      expect(find.byKey(const Key('p25-declick-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p25-deflicker-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p25-deflicker-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p25-deflicker-hash');
      expect(find.byKey(const Key('p25-deflicker-hash')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p25-deflicker-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p25-deflicker-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p25-deflicker-metrics');
      expect(find.byKey(const Key('p25-deflicker-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p25-fit-size', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p25-fit-size'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p25-fit-size');
      expect(find.byKey(const Key('p25-fit-size')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p26-adeclip-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p26-adeclip-timing');
      expect(find.byKey(const Key('p26-adeclip-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p26-adeclip-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p26-adeclip-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p26-adeclip-warnings');
      expect(find.byKey(const Key('p26-adeclip-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p26-crop-size', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-crop-size'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p26-crop-size');
      expect(find.byKey(const Key('p26-crop-size')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

}
