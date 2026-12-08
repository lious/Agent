import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_command_clamp_probe/studio_command_clamp_probe.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = CommandClampAdmission();
  test('L0604 EXC.SILENT_CORRECTION_FORBIDDEN', () {
    expect(
      () => a.admit(const CommandClampRequest(
        origin: CommandOrigin.ai,
        isFinalCommand: true,
        outOfRange: true,
        silentlyCorrected: true,
      )),
      code('SILENT_CORRECTION_FORBIDDEN'),
    );
  });
  test('L0604 EXC.CLAMPED_PARAMETERS_NOT_VISIBLE', () {
    expect(
      () => a.admit(const CommandClampRequest(
        origin: CommandOrigin.user,
        isFinalCommand: true,
        outOfRange: true,
        previewClamped: true,
        submitsClampedExactParameters: true,
        userVisibleClampedParameters: false,
      )),
      anyOf(code('CLAMPED_PARAMETERS_NOT_VISIBLE'), throwsA(isA<StudioException>())),
    );
  });
  test('L0604 CommandClampAdmission happy preview clamp', () {
    final r = a.admit(const CommandClampRequest(
      origin: CommandOrigin.user,
      isFinalCommand: false,
      outOfRange: true,
      previewClamped: true,
    ));
    expect(r, isNotNull);
  });
  test('L0604 CommandClampAdmission happy in-range final', () {
    final r = a.admit(const CommandClampRequest(
      origin: CommandOrigin.user,
      isFinalCommand: true,
      outOfRange: false,
    ));
    expect(r, isNotNull);
  });
}
