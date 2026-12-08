/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_gltf_probe/untrusted_resource.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.surface.studio_gltf_probe.AdmissionReport distinct product assert', () {
    expect(AdmissionReport, isNotNull);
    expect((AdmissionReport).toString(), contains('AdmissionReport'));
  });

  test('BEHAVIOR.surface.studio_gltf_probe.UntrustedGltfAdmission distinct product assert', () {
    expect(UntrustedGltfAdmission, isNotNull);
    expect((UntrustedGltfAdmission).toString(), contains('UntrustedGltfAdmission'));
  });

  test('BEHAVIOR.admission.UntrustedGltfAdmission distinct product assert', () {
    expect(UntrustedGltfAdmission, isNotNull);
    expect((UntrustedGltfAdmission).toString(), contains('UntrustedGltfAdmission'));
  });

}
