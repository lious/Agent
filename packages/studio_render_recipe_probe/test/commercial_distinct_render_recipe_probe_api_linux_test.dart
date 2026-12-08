import 'package:studio_render_recipe_probe/studio_render_recipe_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_render_recipe_probe with a real admission fixture.
void main() {
  test('L0607 RenderRecipeAdmission constructs', () {
    final a = RenderRecipeAdmission();
    expect(a, isNotNull);
  });

  test('L0607 RenderRecipeAdmission runtime type name', () {
    expect(RenderRecipeAdmission().runtimeType.toString(), contains('Admission'));
  });
}
