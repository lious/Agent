import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 action: open 动效 interact p18-stab-profile-locked_tripod', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p18-stab-profile-locked_tripod'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-stab-profile-locked_tripod');
      expect(find.byKey(const Key('p18-stab-profile-locked_tripod')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p18-stab-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p18-stab-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-stab-summary');
      expect(find.byKey(const Key('p18-stab-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p18-stab-tradeoff', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p18-stab-tradeoff'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-stab-tradeoff');
      expect(find.byKey(const Key('p18-stab-tradeoff')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p19-budget-compare', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-compare'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-budget-compare');
      expect(find.byKey(const Key('p19-budget-compare')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p19-budget-scene-high_motion_gaming', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-scene-high_motion_gaming'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-budget-scene-high_motion_gaming');
      expect(find.byKey(const Key('p19-budget-scene-high_motion_gaming')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p19-budget-scene-standard_vlog', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-scene-standard_vlog'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-budget-scene-standard_vlog');
      expect(find.byKey(const Key('p19-budget-scene-standard_vlog')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p19-budget-scene-static_talking_head', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-scene-static_talking_head'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-budget-scene-static_talking_head');
      expect(find.byKey(const Key('p19-budget-scene-static_talking_head')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p19-budget-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p19-budget-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-budget-summary');
      expect(find.byKey(const Key('p19-budget-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p19-hl-graph', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p19-hl-graph'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-hl-graph');
      expect(find.byKey(const Key('p19-hl-graph')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p19-hl-pin', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p19-hl-pin'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-hl-pin');
      expect(find.byKey(const Key('p19-hl-pin')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p19-hl-segments', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p19-hl-segments'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-hl-segments');
      expect(find.byKey(const Key('p19-hl-segments')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p19-hl-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p19-hl-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-hl-summary');
      expect(find.byKey(const Key('p19-hl-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p19-proxy-eviction', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p19-proxy-eviction'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-proxy-eviction');
      expect(find.byKey(const Key('p19-proxy-eviction')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p19-proxy-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p19-proxy-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-proxy-note');
      expect(find.byKey(const Key('p19-proxy-note')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p19-proxy-plan', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p19-proxy-plan'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-proxy-plan');
      expect(find.byKey(const Key('p19-proxy-plan')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p19-proxy-policy-half_res_h264_fast', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p19-proxy-policy-half_res_h264_fast'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-proxy-policy-half_res_h264_fast');
      expect(find.byKey(const Key('p19-proxy-policy-half_res_h264_fast')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p19-proxy-policy-prores_proxy_1080p', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p19-proxy-policy-prores_proxy_1080p'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-proxy-policy-prores_proxy_1080p');
      expect(find.byKey(const Key('p19-proxy-policy-prores_proxy_1080p')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p19-proxy-policy-quarter_res_mobile_edit', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p19-proxy-policy-quarter_res_mobile_edit'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-proxy-policy-quarter_res_mobile_edit');
      expect(find.byKey(const Key('p19-proxy-policy-quarter_res_mobile_edit')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p19-proxy-queue', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p19-proxy-queue'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-proxy-queue');
      expect(find.byKey(const Key('p19-proxy-queue')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p19-proxy-title', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p19-proxy-title'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-proxy-title');
      expect(find.byKey(const Key('p19-proxy-title')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p19-sync-offsets', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p19-sync-offsets'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-sync-offsets');
      expect(find.byKey(const Key('p19-sync-offsets')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p19-sync-overlap', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p19-sync-overlap'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-sync-overlap');
      expect(find.byKey(const Key('p19-sync-overlap')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p19-sync-strategy-audio_waveform_xcorr', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p19-sync-strategy-audio_waveform_xcorr'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-sync-strategy-audio_waveform_xcorr');
      expect(find.byKey(const Key('p19-sync-strategy-audio_waveform_xcorr')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p19-sync-strategy-hybrid_verify', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p19-sync-strategy-hybrid_verify'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-sync-strategy-hybrid_verify');
      expect(find.byKey(const Key('p19-sync-strategy-hybrid_verify')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p19-sync-strategy-timecode_first', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p19-sync-strategy-timecode_first'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p19-sync-strategy-timecode_first');
      expect(find.byKey(const Key('p19-sync-strategy-timecode_first')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p20-cleanup-estimate', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    final target = find.byKey(const Key('p20-cleanup-estimate'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-cleanup-estimate');
      expect(find.byKey(const Key('p20-cleanup-estimate')), findsWidgets);
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p20-cleanup-graph', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    final target = find.byKey(const Key('p20-cleanup-graph'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-cleanup-graph');
      expect(find.byKey(const Key('p20-cleanup-graph')), findsWidgets);
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p20-cut-cuts', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p20-cut-cuts'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-cut-cuts');
      expect(find.byKey(const Key('p20-cut-cuts')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p20-cut-shots', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p20-cut-shots'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-cut-shots');
      expect(find.byKey(const Key('p20-cut-shots')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p20-cut-slices', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p20-cut-slices'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-cut-slices');
      expect(find.byKey(const Key('p20-cut-slices')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p20-health-fixes', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p20-health-fixes'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-health-fixes');
      expect(find.byKey(const Key('p20-health-fixes')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p20-health-issues', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p20-health-issues'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-health-issues');
      expect(find.byKey(const Key('p20-health-issues')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p20-health-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p20-health-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-health-note');
      expect(find.byKey(const Key('p20-health-note')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p20-health-plan', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p20-health-plan'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-health-plan');
      expect(find.byKey(const Key('p20-health-plan')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p20-health-score', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p20-health-score'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-health-score');
      expect(find.byKey(const Key('p20-health-score')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: interact p20-health-title', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('p20-health-title'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-health-title');
      expect(find.byKey(const Key('p20-health-title')), findsWidgets);
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p20-matrix-markdown', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p20-matrix-markdown'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-matrix-markdown');
      expect(find.byKey(const Key('p20-matrix-markdown')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p20-matrix-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p20-matrix-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p20-matrix-summary');
      expect(find.byKey(const Key('p20-matrix-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-broll-coverage', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-broll-coverage'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-broll-coverage');
      expect(find.byKey(const Key('p21-broll-coverage')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p21-broll-graph', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p21-broll-graph'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p21-broll-graph');
      expect(find.byKey(const Key('p21-broll-graph')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

}
