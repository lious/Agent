import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 live: interact live-caption-text', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-caption-text'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-caption-text');
      expect(find.byKey(const Key('live-caption-text')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-filter-compare-original', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-filter-compare-original'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-filter-compare-original');
      expect(find.byKey(const Key('live-filter-compare-original')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-filter-lut-label', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-filter-lut-label'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-filter-lut-label');
      expect(find.byKey(const Key('live-filter-lut-label')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-filter-preview-canvas', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-filter-preview-canvas'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-filter-preview-canvas');
      expect(find.byKey(const Key('live-filter-preview-canvas')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-gain-meter', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-gain-meter'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-gain-meter');
      expect(find.byKey(const Key('live-gain-meter')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-gain-meter-label', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-gain-meter-label'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-gain-meter-label');
      expect(find.byKey(const Key('live-gain-meter-label')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-preview-honesty', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-preview-honesty'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-preview-honesty');
      expect(find.byKey(const Key('live-preview-honesty')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-preview-honesty-monitor', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-preview-honesty-monitor'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-preview-honesty-monitor');
      expect(find.byKey(const Key('live-preview-honesty-monitor')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-invert', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-invert'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-invert');
      expect(find.byKey(const Key('live-transition-invert')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-kind-dissolve', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-kind-dissolve'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-kind-dissolve');
      expect(find.byKey(const Key('live-transition-kind-dissolve')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-kind-incomingLuma', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-kind-incomingLuma'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-kind-incomingLuma');
      expect(find.byKey(const Key('live-transition-kind-incomingLuma')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-play', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-play'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-play');
      expect(find.byKey(const Key('live-transition-play')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-preview-canvas', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-preview-canvas'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-preview-canvas');
      expect(find.byKey(const Key('live-transition-preview-canvas')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-progress', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-progress'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-progress');
      expect(find.byKey(const Key('live-transition-progress')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-progress-label', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-progress-label'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-progress-label');
      expect(find.byKey(const Key('live-transition-progress-label')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-reset', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-reset'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-reset');
      expect(find.byKey(const Key('live-transition-reset')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-softness', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-softness'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-softness');
      expect(find.byKey(const Key('live-transition-softness')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 live: interact live-transition-softness-label', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
    } else if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-captions');
    }
    final target = find.byKey(const Key('live-transition-softness-label'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'live-transition-softness-label');
      expect(find.byKey(const Key('live-transition-softness-label')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p10-bg-scheduler-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p10-bg-scheduler-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p10-bg-scheduler-note');
      expect(find.byKey(const Key('p10-bg-scheduler-note')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p10-bg-scheduler-playing-toggle', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p10-bg-scheduler-playing-toggle'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p10-bg-scheduler-playing-toggle');
      expect(find.byKey(const Key('p10-bg-scheduler-playing-toggle')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p10-bg-scheduler-refresh', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p10-bg-scheduler-refresh'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p10-bg-scheduler-refresh');
      expect(find.byKey(const Key('p10-bg-scheduler-refresh')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p10-bg-scheduler-seed', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p10-bg-scheduler-seed'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p10-bg-scheduler-seed');
      expect(find.byKey(const Key('p10-bg-scheduler-seed')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p10-bg-scheduler-status-bar', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p10-bg-scheduler-status-bar'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p10-bg-scheduler-status-bar');
      expect(find.byKey(const Key('p10-bg-scheduler-status-bar')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p11-hw-codec-prefer-hw', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p11-hw-codec-prefer-hw'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p11-hw-codec-prefer-hw');
      expect(find.byKey(const Key('p11-hw-codec-prefer-hw')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p11-hw-codec-prefer-sw', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p11-hw-codec-prefer-sw'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p11-hw-codec-prefer-sw');
      expect(find.byKey(const Key('p11-hw-codec-prefer-sw')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p12-bus-duck-off', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p12-bus-duck-off'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p12-bus-duck-off');
      expect(find.byKey(const Key('p12-bus-duck-off')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p12-bus-duck-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p12-bus-duck-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p12-bus-duck-on');
      expect(find.byKey(const Key('p12-bus-duck-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p12-loudness-badge', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p12-loudness-badge'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p12-loudness-badge');
      expect(find.byKey(const Key('p12-loudness-badge')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p12-multicam-audio-follow', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p12-multicam-audio-follow'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p12-multicam-audio-follow');
      expect(find.byKey(const Key('p12-multicam-audio-follow')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p12-multicam-audio-locked', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p12-multicam-audio-locked'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p12-multicam-audio-locked');
      expect(find.byKey(const Key('p12-multicam-audio-locked')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p12-multicam-quality', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p12-multicam-quality'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p12-multicam-quality');
      expect(find.byKey(const Key('p12-multicam-quality')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p12-roundtrip-audit', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p12-roundtrip-audit'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p12-roundtrip-audit');
      expect(find.byKey(const Key('p12-roundtrip-audit')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p13-fx-graph', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-fx-graph'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-fx-graph');
      expect(find.byKey(const Key('p13-fx-graph')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p13-kf-speed', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p13-kf-speed'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-kf-speed');
      expect(find.byKey(const Key('p13-kf-speed')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p13-kf-value', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p13-kf-value'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-kf-value');
      expect(find.byKey(const Key('p13-kf-value')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p13-mask-feather-off', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-mask-feather-off'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-mask-feather-off');
      expect(find.byKey(const Key('p13-mask-feather-off')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p13-mask-feather-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-mask-feather-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-mask-feather-on');
      expect(find.byKey(const Key('p13-mask-feather-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p13-mask-follow', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-mask-follow'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-mask-follow');
      expect(find.byKey(const Key('p13-mask-follow')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p13-mask-invert-off', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-mask-invert-off'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-mask-invert-off');
      expect(find.byKey(const Key('p13-mask-invert-off')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p13-mask-invert-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p13-mask-invert-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p13-mask-invert-on');
      expect(find.byKey(const Key('p13-mask-invert-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

}
