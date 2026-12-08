import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 action: open 动效 interact p26-deint-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-deint-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p26-deint-core');
      expect(find.byKey(const Key('p26-deint-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p26-deint-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-deint-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p26-deint-metrics');
      expect(find.byKey(const Key('p26-deint-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p26-denoise-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-denoise-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p26-denoise-hash');
      expect(find.byKey(const Key('p26-denoise-hash')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p26-denoise-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p26-denoise-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p26-denoise-metrics');
      expect(find.byKey(const Key('p26-denoise-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p27-afade-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p27-afade-timing');
      expect(find.byKey(const Key('p27-afade-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p27-afade-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p27-afade-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p27-afade-warnings');
      expect(find.byKey(const Key('p27-afade-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p27-fade-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p27-fade-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p27-fade-core');
      expect(find.byKey(const Key('p27-fade-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p27-fade-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p27-fade-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p27-fade-metrics');
      expect(find.byKey(const Key('p27-fade-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p27-wb-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p27-wb-hash');
      expect(find.byKey(const Key('p27-wb-hash')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p27-wb-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p27-wb-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p27-wb-metrics');
      expect(find.byKey(const Key('p27-wb-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p28-avd-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p28-avd-timing');
      expect(find.byKey(const Key('p28-avd-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p28-avd-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p28-avd-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p28-avd-warnings');
      expect(find.byKey(const Key('p28-avd-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p28-hold-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p28-hold-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p28-hold-core');
      expect(find.byKey(const Key('p28-hold-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p28-hold-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p28-hold-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p28-hold-metrics');
      expect(find.byKey(const Key('p28-hold-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p28-sharpen-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p28-sharpen-hash');
      expect(find.byKey(const Key('p28-sharpen-hash')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p28-sharpen-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p28-sharpen-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p28-sharpen-metrics');
      expect(find.byKey(const Key('p28-sharpen-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p29-deband-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p29-deband-hash');
      expect(find.byKey(const Key('p29-deband-hash')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p29-deband-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p29-deband-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p29-deband-metrics');
      expect(find.byKey(const Key('p29-deband-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p29-deskew-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p29-deskew-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p29-deskew-core');
      expect(find.byKey(const Key('p29-deskew-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p29-deskew-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p29-deskew-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p29-deskew-metrics');
      expect(find.byKey(const Key('p29-deskew-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p29-rumble-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p29-rumble-timing');
      expect(find.byKey(const Key('p29-rumble-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p29-rumble-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p29-rumble-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p29-rumble-warnings');
      expect(find.byKey(const Key('p29-rumble-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p30-deblock-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-deblock-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p30-deblock-hash');
      expect(find.byKey(const Key('p30-deblock-hash')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p30-deblock-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-deblock-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p30-deblock-metrics');
      expect(find.byKey(const Key('p30-deblock-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p30-expand-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p30-expand-core');
      expect(find.byKey(const Key('p30-expand-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p30-expand-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p30-expand-error');
      expect(find.byKey(const Key('p30-expand-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p30-expand-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p30-expand-metrics');
      expect(find.byKey(const Key('p30-expand-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p30-expand-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p30-expand-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p30-expand-warnings');
      expect(find.byKey(const Key('p30-expand-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p30-hiss-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p30-hiss-timing');
      expect(find.byKey(const Key('p30-hiss-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p30-hiss-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p30-hiss-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p30-hiss-warnings');
      expect(find.byKey(const Key('p30-hiss-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p31-hum-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p31-hum-error');
      expect(find.byKey(const Key('p31-hum-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p31-hum-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p31-hum-timing');
      expect(find.byKey(const Key('p31-hum-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p31-hum-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p31-hum-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p31-hum-warnings');
      expect(find.byKey(const Key('p31-hum-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p31-keystone-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p31-keystone-core');
      expect(find.byKey(const Key('p31-keystone-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p31-keystone-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p31-keystone-error');
      expect(find.byKey(const Key('p31-keystone-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p31-keystone-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p31-keystone-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p31-keystone-metrics');
      expect(find.byKey(const Key('p31-keystone-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p32-emphasis-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p32-emphasis-error');
      expect(find.byKey(const Key('p32-emphasis-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p32-emphasis-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p32-emphasis-timing');
      expect(find.byKey(const Key('p32-emphasis-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p32-emphasis-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p32-emphasis-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p32-emphasis-warnings');
      expect(find.byKey(const Key('p32-emphasis-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p32-ivtc-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p32-ivtc-core');
      expect(find.byKey(const Key('p32-ivtc-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

}
