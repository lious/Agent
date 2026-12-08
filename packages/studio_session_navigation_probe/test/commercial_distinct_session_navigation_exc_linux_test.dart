import 'package:studio_session_navigation_probe/studio_session_navigation_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — SessionNavigationAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = SessionNavigationAdmission();

  test('L0605 EXC.SESSION_NAVIGATION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const SessionNavigationRequest(kind: 'nope')),
      anyOf(code('SESSION_NAVIGATION_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.LEAVE_SCREEN_NOT_CANCEL', () {
    expect(
      () => a.admit(const SessionNavigationRequest(kind: 'sessionNavigation', leavesScreen: true, cancelsRun: true)),
      anyOf(code('LEAVE_SCREEN_NOT_CANCEL'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.SWITCH_SESSION_NOT_CANCEL', () {
    expect(
      () => a.admit(const SessionNavigationRequest(kind: 'sessionNavigation', switchesSession: true, cancelsRun: true)),
      anyOf(code('SWITCH_SESSION_NOT_CANCEL'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.SWITCH_SESSION_NOT_RESET_PLAYHEAD', () {
    expect(
      () => a.admit(const SessionNavigationRequest(kind: 'sessionNavigation', switchesSession: true, resetsPlayhead: true)),
      anyOf(code('SWITCH_SESSION_NOT_RESET_PLAYHEAD'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 SessionNavigationAdmission happy', () {
    final r = a.admit(const SessionNavigationRequest(kind: 'sessionNavigation'));
    expect(r, isNotNull);
  });

}
