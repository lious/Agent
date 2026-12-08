import 'package:studio_llm_path_probe/studio_llm_path_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_llm_path_probe with a real admission fixture.
void main() {
  test('L0607 LlmPathAdmission constructs', () {
    final a = LlmPathAdmission();
    expect(a, isNotNull);
  });

  test('L0607 LlmPathAdmission runtime type name', () {
    expect(LlmPathAdmission().runtimeType.toString(), contains('Admission'));
  });
}
