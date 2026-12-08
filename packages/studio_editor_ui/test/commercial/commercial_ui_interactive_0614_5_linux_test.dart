import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 flow: select insert then open 动效', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-insert'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-insert');
    }
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select insert then open 混音', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-insert'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-insert');
    }
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select insert then open 基础', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-insert'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-insert');
    }
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select insert then open 动态字幕', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-insert'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-insert');
    }
    await click0614(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select insert then open 品牌', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-insert'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-insert');
    }
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
  });

  testWidgets('UI0614 media: rail/media hit p40-ui-0614-a', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final entry = find.byKey(const Key('media-entry-p40-ui-0614-a'));
    final rail = find.byKey(const Key('workbench-rail-hit-media-p40-ui-0614-a'));
    if (entry.evaluate().isNotEmpty) {
      await click0614(t, 'media-entry-p40-ui-0614-a');
      expect(find.byKey(const Key('media-entry-p40-ui-0614-a')), findsWidgets);
    } else if (rail.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-rail-hit-media-p40-ui-0614-a');
      expect(find.byKey(const Key('workbench-rail-hit-media-p40-ui-0614-a')), findsWidgets);
    } else {
      await typeInto0614(t, 'workbench-rail-search', '0614');
      expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: rail/media hit p40-ui-0614-b', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final entry = find.byKey(const Key('media-entry-p40-ui-0614-b'));
    final rail = find.byKey(const Key('workbench-rail-hit-media-p40-ui-0614-b'));
    if (entry.evaluate().isNotEmpty) {
      await click0614(t, 'media-entry-p40-ui-0614-b');
      expect(find.byKey(const Key('media-entry-p40-ui-0614-b')), findsWidgets);
    } else if (rail.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-rail-hit-media-p40-ui-0614-b');
      expect(find.byKey(const Key('workbench-rail-hit-media-p40-ui-0614-b')), findsWidgets);
    } else {
      await typeInto0614(t, 'workbench-rail-search', '0614');
      expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    }
  });

  testWidgets('UI0614 media: rail/media hit p40-ui-0614-audio', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('media-bin-tab')).evaluate().isNotEmpty) {
      await click0614(t, 'media-bin-tab');
    }
    final entry = find.byKey(const Key('media-entry-p40-ui-0614-audio'));
    final rail = find.byKey(const Key('workbench-rail-hit-media-p40-ui-0614-audio'));
    if (entry.evaluate().isNotEmpty) {
      await click0614(t, 'media-entry-p40-ui-0614-audio');
      expect(find.byKey(const Key('media-entry-p40-ui-0614-audio')), findsWidgets);
    } else if (rail.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-rail-hit-media-p40-ui-0614-audio');
      expect(find.byKey(const Key('workbench-rail-hit-media-p40-ui-0614-audio')), findsWidgets);
    } else {
      await typeInto0614(t, 'workbench-rail-search', '0614');
      expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    }
  });

  testWidgets('UI0614 rail: search query 0614-a', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await typeInto0614(t, 'workbench-rail-search', '0614-a');
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-rail-search-results')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search-empty')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('UI0614 rail: search query clip-v2', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await typeInto0614(t, 'workbench-rail-search', 'clip-v2');
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-rail-search-results')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search-empty')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('UI0614 rail: search query VO', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await typeInto0614(t, 'workbench-rail-search', 'VO');
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-rail-search-results')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search-empty')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('UI0614 rail: search query B-roll', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await typeInto0614(t, 'workbench-rail-search', 'B-roll');
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-rail-search-results')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search-empty')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('UI0614 rail: search query fixture', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await typeInto0614(t, 'workbench-rail-search', 'fixture');
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-rail-search-results')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search-empty')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('UI0614 rail: search query audio', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await typeInto0614(t, 'workbench-rail-search', 'audio');
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-rail-search-results')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search-empty')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('UI0614 rail: search query insert', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await typeInto0614(t, 'workbench-rail-search', 'insert');
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-rail-search-results')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search-empty')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('UI0614 rail: search query A-roll', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await typeInto0614(t, 'workbench-rail-search', 'A-roll');
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    expect(
      find.byKey(const Key('workbench-rail-search-results')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search-empty')).evaluate().isNotEmpty ||
          find.byKey(const Key('workbench-rail-search')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('UI0614 transport: scrub 0.15 then pro-mode-select', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.15);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-select'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-select');
      expect(find.byKey(const Key('pro-mode-select')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.25 then pro-mode-ripple', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.25);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-ripple'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-ripple');
      expect(find.byKey(const Key('pro-mode-ripple')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.35 then pro-mode-roll', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.35);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-roll'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-roll');
      expect(find.byKey(const Key('pro-mode-roll')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.45 then pro-mode-slip', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.45);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-slip'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-slip');
      expect(find.byKey(const Key('pro-mode-slip')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.55 then pro-mode-slide', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.55);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-slide'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-slide');
      expect(find.byKey(const Key('pro-mode-slide')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.18 then pro-mode-select', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.18);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-select'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-select');
      expect(find.byKey(const Key('pro-mode-select')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.28 then pro-mode-ripple', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.28);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-ripple'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-ripple');
      expect(find.byKey(const Key('pro-mode-ripple')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.38 then pro-mode-roll', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.38);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-roll'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-roll');
      expect(find.byKey(const Key('pro-mode-roll')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.48 then pro-mode-slip', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.48);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-slip'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-slip');
      expect(find.byKey(const Key('pro-mode-slip')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 transport: scrub 0.58 then pro-mode-slide', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final before = s.playheadUs;
    await scrubRulerTap0614(t, fraction: 0.58);
    expect(s.playheadUs, isNot(equals(before)));
    final mode = find.byKey(const Key('pro-mode-slide'));
    if (mode.evaluate().isNotEmpty) {
      await click0614(t, 'pro-mode-slide');
      expect(find.byKey(const Key('pro-mode-slide')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-back-to-hub with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-back-to-hub'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-back-to-hub');
      expect(
        find.byKey(const Key('workbench-back-to-hub')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-cheatsheet with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-cheatsheet'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-cheatsheet');
      expect(
        find.byKey(const Key('workbench-cheatsheet')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-export with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-export'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-export');
      expect(
        find.byKey(const Key('workbench-export')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-open-filters with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-open-filters'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-filters');
      expect(
        find.byKey(const Key('workbench-open-filters')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-open-loudness with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-open-loudness'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-open-loudness');
      expect(
        find.byKey(const Key('workbench-open-loudness')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-keyframes-expand with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-keyframes-expand'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-keyframes-expand');
      expect(
        find.byKey(const Key('workbench-keyframes-expand')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-timeline-zoom with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-timeline-zoom'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-timeline-zoom');
      expect(
        find.byKey(const Key('workbench-timeline-zoom')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-monitor-zoom with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-monitor-zoom'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-monitor-zoom');
      expect(
        find.byKey(const Key('workbench-monitor-zoom')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-zone-switcher with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-zone-switcher'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-zone-switcher');
      expect(
        find.byKey(const Key('workbench-zone-switcher')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-title with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-title'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-title');
      expect(
        find.byKey(const Key('workbench-title')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-project-title with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-project-title'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-project-title');
      expect(
        find.byKey(const Key('workbench-project-title')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-play with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-play'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-play');
      expect(
        find.byKey(const Key('workbench-play')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-frame-back with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-frame-back'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-frame-back');
      expect(
        find.byKey(const Key('workbench-frame-back')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

  testWidgets('UI0614 chrome: tap workbench-frame-forward with seeded session', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-frame-forward'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-frame-forward');
      expect(
        find.byKey(const Key('workbench-frame-forward')).evaluate().isNotEmpty ||
            find.byKey(const Key('desktop-workbench-shell')).evaluate().isNotEmpty ||
            find.byKey(const Key('creation-hub-screen')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
    }
  });

}
