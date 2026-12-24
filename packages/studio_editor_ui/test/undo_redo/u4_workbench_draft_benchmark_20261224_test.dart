// U4 B-5: workbench draft (S-1) unified history path benchmark.
// DesktopWorkbenchSession + DesktopSessionHistoryFacade, cloud Linux CPU only.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_history_facade.dart';
import 'package:studio_editor_ui/workbench_session.dart';

String _hash(Object? v) => jsonEncode(_canon(v));

Object? _canon(Object? v) {
  if (v is Map) {
    final keys = v.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in keys) k: _canon(v[k])};
  }
  if (v is List) return [for (final e in v) _canon(e)];
  return v;
}

/// Draft content hash: professional parameters + clip state, excluding view
/// state such as the playhead.
String draftHash(DesktopWorkbenchSession s) {
  final j = s.toProjectJson();
  return _hash({'professional': j['professional'], 'media': j['media']});
}

Map<String, Object?> stats(List<int> micros) {
  final s = [...micros]..sort();
  double ms(int us) => (us / 1000 * 1000).round() / 1000;
  int pct(double p) {
    final i = (p * s.length).ceil() - 1;
    return s[i < 0 ? 0 : (i >= s.length ? s.length - 1 : i)];
  }
  return {
    'n': s.length,
    'p50Ms': ms(pct(0.50)),
    'p95Ms': ms(pct(0.95)),
    'p99Ms': ms(pct(0.99)),
    'maxMs': ms(s.last),
  };
}

int timed(void Function() body) {
  final sw = Stopwatch()..start();
  body();
  sw.stop();
  return sw.elapsedMicroseconds;
}

Future<int> timedAsync(Future<void> Function() body) async {
  final sw = Stopwatch()..start();
  await body();
  sw.stop();
  return sw.elapsedMicroseconds;
}

const warmup = 5;
const samples = 50;

void panelTweaks(DesktopWorkbenchSession s, int salt) {
  for (var i = 0; i < 50; i++) {
    switch (i % 4) {
      case 0:
        s.professional.set('exposure', 0.1 + ((i + salt) % 80) / 100);
      case 1:
        s.professional.set('contrast', 0.2 + ((i + salt) % 70) / 100);
      case 2:
        s.professional.set('saturation', 0.5 + ((i + salt) % 60) / 100);
      default:
        s.setClipGain('clip-v1', -1.0 - ((i + salt) % 20));
    }
  }
}

void main() {
  test('U4 B-5 workbench draft unified history: panel Apply / Cancel + undo / redo', () async {
    final apply = <int>[], undo = <int>[], redo = <int>[], cancel = <int>[];
    final separate = <int>[], separateUndo = <int>[];
    var hashOk = true;

    // Panel Apply: 50 consecutive tweaks -> 1 history step.
    for (var run = 0; run < warmup + samples; run++) {
      final session = DesktopWorkbenchSession();
      final facade = DesktopSessionHistoryFacade(session);
      try {
        final before = draftHash(session);
        facade.beginPanelSession(label: '调色');
        panelTweaks(session, run);
        final us = await timedAsync(() async {
          await facade.applyPanelSession();
        });
        final applied = draftHash(session);
        if (applied == before || facade.undoDepth != 1) hashOk = false;
        final u = await timedAsync(facade.undo);
        if (draftHash(session) != before) hashOk = false;
        final r = await timedAsync(facade.redo);
        if (draftHash(session) != applied) hashOk = false;
        if (run >= warmup) {
          apply.add(us);
          undo.add(u);
          redo.add(r);
        }
      } finally {
        session.dispose();
      }
    }

    // Comparison: 50 separate committed tweaks + 50 undos.
    for (var run = 0; run < warmup + samples; run++) {
      final session = DesktopWorkbenchSession();
      final facade = DesktopSessionHistoryFacade(session);
      try {
        final before = draftHash(session);
        for (var i = 0; i < 50; i++) {
          final us = timed(() {
            switch (i % 4) {
              case 0:
                session.professional.set('exposure', 0.1 + ((i + run) % 80) / 100);
              case 1:
                session.professional.set('contrast', 0.2 + ((i + run) % 70) / 100);
              case 2:
                session.professional.set('saturation', 0.5 + ((i + run) % 60) / 100);
              default:
                session.setClipGain('clip-v1', -1.0 - ((i + run) % 20));
            }
          });
          if (run >= warmup) separate.add(us);
        }
        final depth = facade.undoDepth;
        for (var i = 0; i < depth; i++) {
          final us = await timedAsync(facade.undo);
          if (run >= warmup) separateUndo.add(us);
        }
        if (draftHash(session) != before) hashOk = false;
      } finally {
        session.dispose();
      }
    }

    // Panel Cancel: existing undo + redo stack preserved, state restored.
    var cancelPreserved = true;
    for (var run = 0; run < warmup + samples; run++) {
      final session = DesktopWorkbenchSession();
      final facade = DesktopSessionHistoryFacade(session);
      try {
        session.professional.set('exposure', 0.25);
        session.professional.set('contrast', 0.40);
        await facade.undo();
        final before = draftHash(session);
        final ud = facade.undoDepth, rd = facade.redoDepth;
        facade.beginPanelSession(label: '调色');
        panelTweaks(session, run);
        final us = timed(facade.cancelPanelSession);
        if (draftHash(session) != before ||
            facade.undoDepth != ud ||
            facade.redoDepth != rd ||
            rd != 1) {
          cancelPreserved = false;
        }
        if (run >= warmup) cancel.add(us);
      } finally {
        session.dispose();
      }
    }

    final report = {
      'scenario': 'B-5 DesktopWorkbenchSession / DesktopSessionHistoryFacade draft history',
      'warmup': warmup,
      'samples': samples,
      'panelApply': stats(apply),
      'panelUndo': stats(undo),
      'panelRedo': stats(redo),
      'separateTweakEach': stats(separate),
      'separateUndoEach': stats(separateUndo),
      'panelCancel': stats(cancel),
      'contentHashMatch': hashOk,
      'cancelRestoredAndStacksPreserved': cancelPreserved,
    };
    // ignore: avoid_print
    print('U4_B5 ${jsonEncode(report)}');
    expect(hashOk, isTrue);
    expect(cancelPreserved, isTrue);
    expect(apply.length, samples);
    expect(cancel.length, samples);
  });
}
