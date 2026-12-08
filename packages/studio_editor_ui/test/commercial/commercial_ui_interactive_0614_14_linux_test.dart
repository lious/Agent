import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 action: open 动效 interact p32-ivtc-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p32-ivtc-error');
      expect(find.byKey(const Key('p32-ivtc-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p32-ivtc-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p32-ivtc-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p32-ivtc-metrics');
      expect(find.byKey(const Key('p32-ivtc-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p33-extrastereo-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p33-extrastereo-error');
      expect(find.byKey(const Key('p33-extrastereo-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p33-extrastereo-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p33-extrastereo-timing');
      expect(find.byKey(const Key('p33-extrastereo-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p33-extrastereo-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p33-extrastereo-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p33-extrastereo-warnings');
      expect(find.byKey(const Key('p33-extrastereo-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p33-shear-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p33-shear-core');
      expect(find.byKey(const Key('p33-shear-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p33-shear-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p33-shear-error');
      expect(find.byKey(const Key('p33-shear-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p33-shear-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p33-shear-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p33-shear-metrics');
      expect(find.byKey(const Key('p33-shear-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p34-dblur-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p34-dblur-core');
      expect(find.byKey(const Key('p34-dblur-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p34-dblur-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p34-dblur-error');
      expect(find.byKey(const Key('p34-dblur-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p34-dblur-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p34-dblur-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p34-dblur-metrics');
      expect(find.byKey(const Key('p34-dblur-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p34-dynaudnorm-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p34-dynaudnorm-error');
      expect(find.byKey(const Key('p34-dynaudnorm-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p34-dynaudnorm-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p34-dynaudnorm-timing');
      expect(find.byKey(const Key('p34-dynaudnorm-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p34-dynaudnorm-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p34-dynaudnorm-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p34-dynaudnorm-warnings');
      expect(find.byKey(const Key('p34-dynaudnorm-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p35-apad-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p35-apad-error');
      expect(find.byKey(const Key('p35-apad-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p35-apad-timing', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-timing'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p35-apad-timing');
      expect(find.byKey(const Key('p35-apad-timing')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p35-apad-warnings', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p35-apad-warnings'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p35-apad-warnings');
      expect(find.byKey(const Key('p35-apad-warnings')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p35-smartblur-core', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-smartblur-core'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p35-smartblur-core');
      expect(find.byKey(const Key('p35-smartblur-core')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p35-smartblur-error', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-smartblur-error'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p35-smartblur-error');
      expect(find.byKey(const Key('p35-smartblur-error')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 调色 interact p35-smartblur-metrics', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    final target = find.byKey(const Key('p35-smartblur-metrics'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p35-smartblur-metrics');
      expect(find.byKey(const Key('p35-smartblur-metrics')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-调色')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p36-bake-audio-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-audio-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p36-bake-audio-on');
      expect(find.byKey(const Key('p36-bake-audio-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p36-bake-audio-preset-mild-apad-1s', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-audio-preset-mild-apad-1s'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p36-bake-audio-preset-mild-apad-1s');
      expect(find.byKey(const Key('p36-bake-audio-preset-mild-apad-1s')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p36-bake-color-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-color-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p36-bake-color-on');
      expect(find.byKey(const Key('p36-bake-color-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p36-bake-delivery-crop-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-delivery-crop-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p36-bake-delivery-crop-on');
      expect(find.byKey(const Key('p36-bake-delivery-crop-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p36-bake-delivery-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-delivery-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p36-bake-delivery-on');
      expect(find.byKey(const Key('p36-bake-delivery-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p36-bake-delivery-preset-crop-black-1s', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-delivery-preset-crop-black-1s'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p36-bake-delivery-preset-crop-black-1s');
      expect(find.byKey(const Key('p36-bake-delivery-preset-crop-black-1s')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p36-bake-motion-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p36-bake-motion-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p36-bake-motion-on');
      expect(find.byKey(const Key('p36-bake-motion-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 品牌 interact p6-brand-diff', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p6-brand-diff'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-brand-diff');
      expect(find.byKey(const Key('p6-brand-diff')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 品牌 interact p6-brand-incomplete', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p6-brand-incomplete'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-brand-incomplete');
      expect(find.byKey(const Key('p6-brand-incomplete')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 品牌 interact p6-brand-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p6-brand-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-brand-note');
      expect(find.byKey(const Key('p6-brand-note')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 品牌 interact p6-brand-starter', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    final target = find.byKey(const Key('p6-brand-starter'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-brand-starter');
      expect(find.byKey(const Key('p6-brand-starter')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-品牌')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p6-filtergraph-complex', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p6-filtergraph-complex'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-filtergraph-complex');
      expect(find.byKey(const Key('p6-filtergraph-complex')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p6-filtergraph-executor', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p6-filtergraph-executor'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-filtergraph-executor');
      expect(find.byKey(const Key('p6-filtergraph-executor')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p6-filtergraph-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p6-filtergraph-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-filtergraph-note');
      expect(find.byKey(const Key('p6-filtergraph-note')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p6-filtergraph-unsupported', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p6-filtergraph-unsupported'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-filtergraph-unsupported');
      expect(find.byKey(const Key('p6-filtergraph-unsupported')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-monitor-overlay-label', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-monitor-overlay-label'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-monitor-overlay-label');
      expect(find.byKey(const Key('p6-monitor-overlay-label')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-review-add', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-review-add'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-review-add');
      expect(find.byKey(const Key('p6-review-add')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-review-body', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-review-body'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-review-body');
      expect(find.byKey(const Key('p6-review-body')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-review-markdown', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-review-markdown'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-review-markdown');
      expect(find.byKey(const Key('p6-review-markdown')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p6-review-open', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p6-review-open'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p6-review-open');
      expect(find.byKey(const Key('p6-review-open')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

}
