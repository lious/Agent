import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_output_assurance_probe/studio_output_assurance_probe.dart';
import 'package:test/test.dart';

/// ADR 0603 — OutputAssuranceAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  const a = OutputAssuranceAdmission();

  test('L0603 EXC.OUTPUT_ASSURANCE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const OutputAssuranceRequest(
        kind: 'license',
        exclusivity: OutputAssurance.notGuaranteed,
        copyrightability: OutputAssurance.notGuaranteed,
        nonInfringement: OutputAssurance.notGuaranteed,
      )),
      code('OUTPUT_ASSURANCE_KIND_UNKNOWN'),
    );
  });

  test('L0603 EXC.OUTPUT_EXCLUSIVITY_NOT_GUARANTEED', () {
    expect(
      () => a.admit(const OutputAssuranceRequest(
        kind: 'outputAssurance',
        exclusivity: OutputAssurance.guaranteed,
        copyrightability: OutputAssurance.notGuaranteed,
        nonInfringement: OutputAssurance.notGuaranteed,
      )),
      code('OUTPUT_EXCLUSIVITY_NOT_GUARANTEED'),
    );
  });

  test('L0603 EXC.OUTPUT_COPYRIGHTABILITY_NOT_GUARANTEED', () {
    expect(
      () => a.admit(const OutputAssuranceRequest(
        kind: 'outputAssurance',
        exclusivity: OutputAssurance.notGuaranteed,
        copyrightability: OutputAssurance.guaranteed,
        nonInfringement: OutputAssurance.notGuaranteed,
      )),
      code('OUTPUT_COPYRIGHTABILITY_NOT_GUARANTEED'),
    );
  });

  test('L0603 EXC.OUTPUT_NONINFRINGEMENT_NOT_GUARANTEED', () {
    expect(
      () => a.admit(const OutputAssuranceRequest(
        kind: 'outputAssurance',
        exclusivity: OutputAssurance.notGuaranteed,
        copyrightability: OutputAssurance.notGuaranteed,
        nonInfringement: OutputAssurance.guaranteed,
      )),
      code('OUTPUT_NONINFRINGEMENT_NOT_GUARANTEED'),
    );
  });

  test('L0603 OutputAssuranceAdmission happy disclosure', () {
    final d = a.admit(const OutputAssuranceRequest(
      kind: 'outputAssurance',
      exclusivity: OutputAssurance.notGuaranteed,
      copyrightability: OutputAssurance.notGuaranteed,
      nonInfringement: OutputAssurance.notGuaranteed,
    ));
    expect(d.text, isNotEmpty);
  });
}
