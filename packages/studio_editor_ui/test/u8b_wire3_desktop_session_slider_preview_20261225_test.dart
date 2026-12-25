import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  test('T1: 50 in-session slider ticks do no full professional JSON round trip and do not grow undo', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.professional.set('exposure', 0.1);
    final undoBefore = session.undoDepth;
    session.professional.beginSliderGesture('exposure');
    expect(session.hasActivePanelSession, isTrue);
    final copiesBefore = session.debugProfessionalJsonRoundTrips;
    for (var i = 1; i <= 50; i++) {
      session.professional.set('exposure', i / 100);
    }
    expect(session.debugProfessionalJsonRoundTrips, copiesBefore);
    expect(session.undoDepth, undoBefore);
    expect(session.professional.number('exposure', -1), closeTo(0.50, 1e-9));
    session.professional.endSliderGesture();
    expect(session.hasActivePanelSession, isFalse);
    expect(session.undoDepth, undoBefore + 1);
    session.undo();
    expect(session.professional.number('exposure', -1), closeTo(0.1, 1e-9));
  });

  test('T2: cancel and net no-op apply restore the pre-gesture value and keep redo', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.professional.set('exposure', 0.2);
    session.professional.set('exposure', 0.4);
    session.undo();
    expect(session.redoDepth, 1);
    final undoBefore = session.undoDepth;
    final redoBefore = session.redoDepth;

    session.professional.beginSliderGesture('exposure');
    for (var i = 1; i <= 8; i++) {
      session.professional.set('exposure', 0.4 + i / 100);
    }
    session.cancelPanelSession();
    expect(session.professional.number('exposure', -1), closeTo(0.2, 1e-9));
    expect(session.undoDepth, undoBefore);
    expect(session.redoDepth, redoBefore);

    session.professional.beginSliderGesture('exposure');
    session.professional.set('exposure', 0.9);
    session.professional.set('exposure', 0.2);
    session.professional.endSliderGesture();
    expect(session.professional.number('exposure', -1), closeTo(0.2, 1e-9));
    expect(session.undoDepth, undoBefore);
    expect(session.redoDepth, redoBefore);
  });

  test('T3: mixer slider ticks inside the gesture skip full JSON round trips and apply as one undo', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final track = session.tracks.firstWhere((t) => t.id == 'A1').id;
    session.professional.setMixer(track, 'gain', -3.0);
    final undoBefore = session.undoDepth;
    session.professional.beginSliderGesture('mixer-$track-gain');
    final copiesBefore = session.debugProfessionalJsonRoundTrips;
    for (var i = 0; i < 20; i++) {
      session.professional.setMixer(track, 'gain', -3.0 + i);
    }
    expect(session.debugProfessionalJsonRoundTrips, copiesBefore);
    expect(session.undoDepth, undoBefore);
    session.professional.endSliderGesture();
    expect(session.undoDepth, undoBefore + 1);
    session.undo();
    final mixer = session.professional.data['mixer'];
    final row = mixer is Map ? mixer[track] : null;
    expect(row is Map ? row['gain'] : null, -3.0);
  });

  test('T4: outside a panel session, set still deep-copies and records undo', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final copiesBefore = session.debugProfessionalJsonRoundTrips;
    final undoBefore = session.undoDepth;
    session.professional.set('exposure', 0.33);
    expect(session.debugProfessionalJsonRoundTrips, greaterThan(copiesBefore));
    expect(session.undoDepth, undoBefore + 1);
  });

  test('T5: baseline snapshot stays isolated from in-session nested writes', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.professional.set('exposure', 0.25);
    session.professional.beginSliderGesture('exposure');
    session.professional.set('exposure', 0.8);
    final live = session.professional.data['clips'];
    expect(live, isA<Map>());
    session.cancelPanelSession();
    expect(session.professional.number('exposure', -1), closeTo(0.25, 1e-9));
  });

  test('T6: Web-safe sources stay free of dart:io and flutter/material.dart', () {
    for (final path in [
      'lib/workbench_session.dart',
      'lib/professional_workbench_controller.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(src.contains("import 'dart:io'"), isFalse, reason: path);
      expect(src.contains('package:flutter/material.dart'), isFalse, reason: path);
    }
  });
}
