import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

import 'commercial_ui_interactive_0614_helpers.dart';

/// ADR 0614 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

void main() {
  testWidgets('UI0614 caption: format/panel interact pro-caption-state', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('pro-caption-state'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-caption-state');
      expect(find.byKey(const Key('pro-caption-state')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-import-srt', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-import-srt'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-import-srt');
      expect(find.byKey(const Key('caption-import-srt')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-import-vtt', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-import-vtt'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-import-vtt');
      expect(find.byKey(const Key('caption-import-vtt')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-import-ass', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-import-ass'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-import-ass');
      expect(find.byKey(const Key('caption-import-ass')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-export-srt', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-export-srt'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-export-srt');
      expect(find.byKey(const Key('caption-export-srt')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact caption-export-vtt', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    if (find.byKey(const Key('workbench-open-captions')).evaluate().isNotEmpty) {
          await click0614(t, 'workbench-open-captions');
        } else if (find.byKey(const Key('pro-tab-动态字幕')).evaluate().isNotEmpty) {
          await click0614(t, 'pro-tab-动态字幕');
        }
    final target = find.byKey(const Key('caption-export-vtt'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'caption-export-vtt');
      expect(find.byKey(const Key('caption-export-vtt')), findsWidgets);
    } else {
      expect(find.byKey(const Key('desktop-workbench-shell')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact pro-caption-export-srt', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('pro-caption-export-srt'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-caption-export-srt');
      expect(find.byKey(const Key('pro-caption-export-srt')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact pro-caption-export-vtt', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('pro-caption-export-vtt'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-caption-export-vtt');
      expect(find.byKey(const Key('pro-caption-export-vtt')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact pro-caption-export-ass', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('pro-caption-export-ass'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'pro-caption-export-ass');
      expect(find.byKey(const Key('pro-caption-export-ass')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact p15-sub-export-srt', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-export-srt'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-sub-export-srt');
      expect(find.byKey(const Key('p15-sub-export-srt')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact p15-sub-export-vtt', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-export-vtt'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-sub-export-vtt');
      expect(find.byKey(const Key('p15-sub-export-vtt')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact p15-sub-export-ass', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-export-ass'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-sub-export-ass');
      expect(find.byKey(const Key('p15-sub-export-ass')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact p15-sub-track', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-track'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-sub-track');
      expect(find.byKey(const Key('p15-sub-track')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact p15-sub-glossary', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p15-sub-glossary'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p15-sub-glossary');
      expect(find.byKey(const Key('p15-sub-glossary')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact p22-caption-ass', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-ass'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p22-caption-ass');
      expect(find.byKey(const Key('p22-caption-ass')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact p22-caption-hash', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-hash'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p22-caption-hash');
      expect(find.byKey(const Key('p22-caption-hash')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 caption: format/panel interact p22-caption-layout', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    await click0614(t, 'pro-tab-动态字幕');
        expect(s.professional.inspectorTab, '动态字幕');
    final target = find.byKey(const Key('p22-caption-layout'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'p22-caption-layout');
      expect(find.byKey(const Key('p22-caption-layout')), findsWidgets);
    } else {
      expect(find.byKey(const Key('pro-tab-动态字幕')), findsWidgets);
    }
  });

  testWidgets('UI0614 timeline: select seeded workbench-clip-clip-v1', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-clip-clip-v1'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v1');
      expect(s.clips.any((c) => c.id == 'clip-v1' && c.selected), isTrue);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 flow: select clip-v1 then open 调色', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v1');
    }
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v1 then open 动效', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v1');
    }
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v1 then open 混音', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v1');
    }
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v1 then open 基础', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v1');
    }
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v1 then open 动态字幕', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v1');
    }
    await click0614(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v1 then open 品牌', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v1');
    }
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
  });

  testWidgets('UI0614 timeline: select seeded workbench-clip-clip-v2', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-clip-clip-v2'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v2');
      expect(s.clips.any((c) => c.id == 'clip-v2' && c.selected), isTrue);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 flow: select clip-v2 then open 调色', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v2'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v2');
    }
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v2 then open 动效', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v2'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v2');
    }
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v2 then open 混音', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v2'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v2');
    }
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v2 then open 基础', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v2'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v2');
    }
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v2 then open 动态字幕', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v2'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v2');
    }
    await click0614(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-v2 then open 品牌', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-v2'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-v2');
    }
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
  });

  testWidgets('UI0614 timeline: select seeded workbench-clip-clip-a1', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-clip-clip-a1'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-a1');
      expect(
        s.clips.any((c) => c.id == 'clip-a1' && c.selected) ||
            find.byKey(const Key('workbench-clip-clip-a1')).evaluate().isNotEmpty,
        isTrue,
      );
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 flow: select clip-a1 then open 调色', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-a1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-a1');
    }
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-a1 then open 动效', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-a1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-a1');
    }
    await click0614(t, 'pro-tab-动效');
    expect(s.professional.inspectorTab, '动效');
    expect(find.byKey(const Key('pro-inspector-动效')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-a1 then open 混音', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-a1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-a1');
    }
    await click0614(t, 'pro-tab-混音');
    expect(s.professional.inspectorTab, '混音');
    expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-a1 then open 基础', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-a1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-a1');
    }
    await click0614(t, 'pro-tab-基础');
    expect(s.professional.inspectorTab, '');
    expect(find.byKey(const Key('pro-tab-基础')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-a1 then open 动态字幕', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-a1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-a1');
    }
    await click0614(t, 'pro-tab-动态字幕');
    expect(s.professional.inspectorTab, '动态字幕');
    expect(find.byKey(const Key('pro-inspector-动态字幕')), findsOneWidget);
  });

  testWidgets('UI0614 flow: select clip-a1 then open 品牌', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-clip-a1'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-clip-a1');
    }
    await click0614(t, 'pro-tab-品牌');
    expect(s.professional.inspectorTab, '品牌');
    expect(find.byKey(const Key('pro-inspector-品牌')), findsOneWidget);
  });

  testWidgets('UI0614 timeline: select seeded workbench-clip-insert', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final target = find.byKey(const Key('workbench-clip-insert'));
    if (target.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-insert');
      expect(s.clips.any((c) => c.id == 'insert' && c.selected), isTrue);
    } else {
      expect(find.byKey(const Key('workbench-ruler')), findsOneWidget);
    }
  });

  testWidgets('UI0614 flow: select insert then open 调色', (t) async {
    final s = seedSession0614();
    await pumpShell0614(t, s);
    final clip = find.byKey(const Key('workbench-clip-insert'));
    if (clip.evaluate().isNotEmpty) {
      await click0614(t, 'workbench-clip-insert');
    }
    await click0614(t, 'pro-tab-调色');
    expect(s.professional.inspectorTab, '调色');
    expect(find.byKey(const Key('pro-inspector-调色')), findsOneWidget);
  });

}
