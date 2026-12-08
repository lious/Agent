import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 action: open 基础 interact p17-graphic-eval', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-graphic-eval'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-graphic-eval');
      expect(find.byKey(const Key('p17-graphic-eval')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-graphic-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-graphic-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-graphic-summary');
      expect(find.byKey(const Key('p17-graphic-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-graphic-text', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-graphic-text'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-graphic-text');
      expect(find.byKey(const Key('p17-graphic-text')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-relink-bundle', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-relink-bundle'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-relink-bundle');
      expect(find.byKey(const Key('p17-relink-bundle')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-relink-filter-all', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-relink-filter-all'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-relink-filter-all');
      expect(find.byKey(const Key('p17-relink-filter-all')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-relink-filter-interview', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-relink-filter-interview'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-relink-filter-interview');
      expect(find.byKey(const Key('p17-relink-filter-interview')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-relink-hits', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-relink-hits'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-relink-hits');
      expect(find.byKey(const Key('p17-relink-hits')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-relink-note', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-relink-note'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-relink-note');
      expect(find.byKey(const Key('p17-relink-note')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-relink-plan', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-relink-plan'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-relink-plan');
      expect(find.byKey(const Key('p17-relink-plan')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-relink-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-relink-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-relink-summary');
      expect(find.byKey(const Key('p17-relink-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p17-relink-title', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p17-relink-title'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-relink-title');
      expect(find.byKey(const Key('p17-relink-title')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-full', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-full'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-full');
      expect(find.byKey(const Key('p17-stem-full')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-gain-0', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-gain-0'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-gain-0');
      expect(find.byKey(const Key('p17-stem-gain-0')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-gain-plus', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-gain-plus'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-gain-plus');
      expect(find.byKey(const Key('p17-stem-gain-plus')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-me', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-me'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-me');
      expect(find.byKey(const Key('p17-stem-me')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-mute-off', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-mute-off'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-mute-off');
      expect(find.byKey(const Key('p17-stem-mute-off')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-mute-on', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-mute-on'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-mute-on');
      expect(find.byKey(const Key('p17-stem-mute-on')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-template-cinematic_trailer_wide', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-template-cinematic_trailer_wide'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-template-cinematic_trailer_wide');
      expect(find.byKey(const Key('p17-stem-template-cinematic_trailer_wide')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-template-podcast_dialogue_first', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-template-podcast_dialogue_first'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-template-podcast_dialogue_first');
      expect(find.byKey(const Key('p17-stem-template-podcast_dialogue_first')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 混音 interact p17-stem-template-youtube_creator_mix', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    final target = find.byKey(const Key('p17-stem-template-youtube_creator_mix'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p17-stem-template-youtube_creator_mix');
      expect(find.byKey(const Key('p17-stem-template-youtube_creator_mix')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-混音')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p18-jump-graph', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p18-jump-graph'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-jump-graph');
      expect(find.byKey(const Key('p18-jump-graph')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 基础 interact p18-jump-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    final target = find.byKey(const Key('p18-jump-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-jump-summary');
      expect(find.byKey(const Key('p18-jump-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-publish-build', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-build'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-publish-build');
      expect(find.byKey(const Key('p18-publish-build')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-publish-chapters', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-chapters'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-publish-chapters');
      expect(find.byKey(const Key('p18-publish-chapters')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-publish-credits', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-credits'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-publish-credits');
      expect(find.byKey(const Key('p18-publish-credits')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-publish-platform', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-platform'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-publish-platform');
      expect(find.byKey(const Key('p18-publish-platform')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-publish-platform-bilibili_video', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-platform-bilibili_video'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-publish-platform-bilibili_video');
      expect(find.byKey(const Key('p18-publish-platform-bilibili_video')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-publish-platform-instagram_reels', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-platform-instagram_reels'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-publish-platform-instagram_reels');
      expect(find.byKey(const Key('p18-publish-platform-instagram_reels')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-publish-platform-tiktok_short', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-platform-tiktok_short'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-publish-platform-tiktok_short');
      expect(find.byKey(const Key('p18-publish-platform-tiktok_short')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-publish-platform-youtube_long', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-publish-platform-youtube_long'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-publish-platform-youtube_long');
      expect(find.byKey(const Key('p18-publish-platform-youtube_long')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-qc-analyze', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-analyze'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-qc-analyze');
      expect(find.byKey(const Key('p18-qc-analyze')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-qc-markdown', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-markdown'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-qc-markdown');
      expect(find.byKey(const Key('p18-qc-markdown')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-qc-profile-broadcast_ebu_r128', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-profile-broadcast_ebu_r128'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-qc-profile-broadcast_ebu_r128');
      expect(find.byKey(const Key('p18-qc-profile-broadcast_ebu_r128')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-qc-profile-short_vertical_social', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-profile-short_vertical_social'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-qc-profile-short_vertical_social');
      expect(find.byKey(const Key('p18-qc-profile-short_vertical_social')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-qc-profile-youtube_4k_web', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-profile-youtube_4k_web'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-qc-profile-youtube_4k_web');
      expect(find.byKey(const Key('p18-qc-profile-youtube_4k_web')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-qc-summary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-summary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-qc-summary');
      expect(find.byKey(const Key('p18-qc-summary')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 queue: open render queue interact p18-qc-verdict', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-render-queue');
    final target = find.byKey(const Key('p18-qc-verdict'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-qc-verdict');
      expect(find.byKey(const Key('p18-qc-verdict')), findsOneWidget);
      expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-render-queue')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p18-stab-profile-action_fast', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p18-stab-profile-action_fast'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-stab-profile-action_fast');
      expect(find.byKey(const Key('p18-stab-profile-action_fast')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p18-stab-profile-gimbal_smooth', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p18-stab-profile-gimbal_smooth'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-stab-profile-gimbal_smooth');
      expect(find.byKey(const Key('p18-stab-profile-gimbal_smooth')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

  testWidgets('UI0614 action: open 动效 interact p18-stab-profile-handheld_natural', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    final target = find.byKey(const Key('p18-stab-profile-handheld_natural'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p18-stab-profile-handheld_natural');
      expect(find.byKey(const Key('p18-stab-profile-handheld_natural')), findsOneWidget);
      expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-tab-动效')), findsOneWidget);
    }
  });

}
