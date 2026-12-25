import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Slice U9: undo / redo and panel cancel keep the user's current playhead
/// (LP-10 / LP-11), clamp it to the restored timeline duration, and a panel
/// Apply with no real edit is not polluted by a playhead-only change.
/// Cloud Linux Flutter test scope only.

double _gain(DesktopWorkbenchSession s, String id) =>
    s.clips.firstWhere((c) => c.id == id).gainDb;

void main() {
  group('Slice U9 playhead preservation (LP-10 / LP-11)', () {
    test('T1: undo and redo keep the playhead where the user moved it', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);

      s.playheadUs = 1000000;
      s.setClipGain('clip-a1', -6.0);
      expect(_gain(s, 'clip-a1'), -6.0);
      expect(s.undoDepth, 1);

      // User moves the playhead after the edit (剪映: 撤销不拉回播放头).
      s.playheadUs = 6500000;
      final durationBefore = s.timelineDurationUs;

      s.undo();
      expect(_gain(s, 'clip-a1'), 0.0, reason: 'undo restores clip content');
      expect(s.redoDepth, 1);
      expect(s.timelineDurationUs, durationBefore);
      expect(
        s.playheadUs,
        6500000,
        reason: 'LP-10: undo must not pull the playhead back to the snapshot',
      );

      s.playheadUs = 3000000;
      s.redo();
      expect(_gain(s, 'clip-a1'), -6.0, reason: 'redo re-applies clip content');
      expect(s.undoDepth, 1);
      expect(
        s.playheadUs,
        3000000,
        reason: 'LP-10: redo must not pull the playhead back to the snapshot',
      );
    });

    test(
      'T2: undo that shortens the timeline clamps the playhead to the new end and re-anchors the clock',
      () {
        var monoUs = 0;
        final s = DesktopWorkbenchSession(
          playbackMonotonicClockUs: () => monoUs,
        );
        addTearDown(s.dispose);

        // Insert at 6 s so the undo snapshot playhead (6 s) differs both from 0
        // and from the restored end, making a wrong restore observable.
        s.playheadUs = 6000000;
        final baseDuration = s.timelineDurationUs;
        expect(baseDuration, 10000000);
        s.insertClip(
          label: 'u9-tail',
          trackId: 'V1',
          durationUs: 6000000,
          overwrite: true,
        );
        final grownDuration = s.timelineDurationUs;
        expect(grownDuration, greaterThan(baseDuration));
        expect(s.undoDepth, 1);

        // Just inside the new tail: starting exactly at the end auto-stops.
        s.playheadUs = grownDuration - 500000;
        s.isPlaying = true;
        s.tickPlaybackClock();
        expect(s.playbackClock.isActive, isTrue);
        expect(s.playheadUs, grownDuration - 500000);
        expect(s.playheadUs, greaterThan(baseDuration));

        s.undo();
        final restoredDuration = s.timelineDurationUs;
        expect(restoredDuration, baseDuration);
        expect(
          s.playheadUs,
          restoredDuration,
          reason:
              'LP-10: playhead beyond the shortened end clamps to the new end, not 0 and not the snapshot',
        );
        expect(s.playheadUs, isNot(0));
        expect(s.playheadUs, isNot(6000000));
        expect(
          s.playbackClock.isActive,
          isFalse,
          reason: 'clamped while playing: playback clock must be re-anchored',
        );
        expect(s.isPlaying, isTrue);
      },
    );

    test(
      'T3: cancelling a panel session restores parameters but keeps the playhead and uninterrupted playback',
      () {
        var monoUs = 0;
        final s = DesktopWorkbenchSession(
          playbackMonotonicClockUs: () => monoUs,
        );
        addTearDown(s.dispose);

        s.setClipGain('clip-a1', -3.0);
        s.setClipGain('clip-a1', -6.0);
        s.undo();
        expect(_gain(s, 'clip-a1'), -3.0);
        expect(s.undoDepth, 1);
        expect(s.redoDepth, 1);

        s.playheadUs = 1000000;
        s.beginPanelSession(label: '音频增益');
        s.setClipGain('clip-a1', -12.0);
        expect(_gain(s, 'clip-a1'), -12.0);

        s.isPlaying = true;
        s.tickPlaybackClock();
        expect(s.playbackClock.isActive, isTrue);
        // Playback / drag advances the playhead while the panel is open.
        s.playheadUs = 4500000;

        s.cancelPanelSession();
        expect(s.hasActivePanelSession, isFalse);
        expect(_gain(s, 'clip-a1'), -3.0, reason: 'cancel rolls back params');
        expect(s.undoDepth, 1);
        expect(s.redoDepth, 1);
        expect(
          s.playheadUs,
          4500000,
          reason: 'LP-11: cancel must not pull the playhead back to panel open',
        );
        expect(s.isPlaying, isTrue);
        expect(
          s.playbackClock.isActive,
          isTrue,
          reason:
              'LP-11: no out-of-range clamp, so continuous playback is not interrupted',
        );
      },
    );

    test(
      'T3b: cancelling a panel session whose rollback shortens the timeline clamps the playhead',
      () {
        var monoUs = 0;
        final s = DesktopWorkbenchSession(
          playbackMonotonicClockUs: () => monoUs,
        );
        addTearDown(s.dispose);

        s.playheadUs = 6000000;
        s.beginPanelSession(label: '插入');
        s.insertClip(
          label: 'u9-panel-tail',
          trackId: 'V1',
          durationUs: 6000000,
          overwrite: true,
        );
        final grown = s.timelineDurationUs;
        expect(grown, greaterThan(10000000));
        s.playheadUs = grown - 500000;
        s.isPlaying = true;
        s.tickPlaybackClock();
        expect(s.playbackClock.isActive, isTrue);

        s.cancelPanelSession();
        expect(s.timelineDurationUs, 10000000);
        expect(s.playheadUs, 10000000);
        expect(s.undoDepth, 0);
        expect(s.playbackClock.isActive, isFalse);
      },
    );

    test(
      'T4: panel Apply with only a playhead move is a no-op and keeps the redo stack',
      () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);

        s.setClipGain('clip-a1', -3.0);
        s.setClipGain('clip-a1', -6.0);
        s.undo();
        expect(s.undoDepth, 1);
        expect(s.redoDepth, 1);

        s.playheadUs = 1000000;
        s.beginPanelSession(label: '调色');
        expect(s.activePanelSessionHasChanges, isFalse);
        s.playheadUs = 7000000;
        expect(
          s.activePanelSessionHasChanges,
          isFalse,
          reason: 'moving the playhead is not an edit',
        );
        final applied = s.applyPanelSession();
        expect(applied, isFalse, reason: 'no real edit: Apply is a no-op');
        expect(s.hasActivePanelSession, isFalse);
        expect(s.undoDepth, 1);
        expect(
          s.redoDepth,
          1,
          reason: 'a playhead-only Apply must not clear the redo stack',
        );
        expect(s.playheadUs, 7000000);
        expect(s.toProjectJson()['playheadUs'], 7000000);
        expect(s.toProjectJson().containsKey('playheadUs'), isTrue);

        // A real edit inside the panel is still committed as one undo step.
        s.beginPanelSession(label: '调色');
        s.setClipGain('clip-a1', -9.0);
        s.playheadUs = 2000000;
        expect(s.activePanelSessionHasChanges, isTrue);
        expect(s.applyPanelSession(), isTrue);
        expect(s.undoDepth, 2);
        expect(s.redoDepth, 0);
        expect(_gain(s, 'clip-a1'), -9.0);
        s.undo();
        expect(_gain(s, 'clip-a1'), -3.0);
      },
    );

    test('T5: static Web-safe and red-line guard on workbench_session.dart', () {
      final file = File('lib/workbench_session.dart');
      expect(file.existsSync(), isTrue);
      final src = file.readAsStringSync();
      for (final banned in [
        "import 'dart:io'",
        "import 'dart:ffi'",
        "import 'dart:isolate'",
        "import 'dart:html'",
        "import 'package:flutter/material.dart'",
        'showDialog',
      ]) {
        expect(src.contains(banned), isFalse, reason: 'banned: $banned');
      }
      expect(src.contains('String _panelEditFingerprint()'), isTrue);
      expect(
        RegExp(r"jsonEncode\(toProjectJson\(\)\)").hasMatch(src),
        isFalse,
        reason: 'panel fingerprints must go through _panelEditFingerprint()',
      );
    });
  });
}
