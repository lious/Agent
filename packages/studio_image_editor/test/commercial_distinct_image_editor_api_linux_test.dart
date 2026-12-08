import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_image_editor/image_document.dart';
import 'package:studio_image_editor/layer.dart';
import 'package:test/test.dart';

void main() {
  Namespace ns() => Namespace('app', 'tenant', 'ws');

  test('L0607 ImageDocument rejects tiny canvas', () {
    expect(
      () => ImageDocument(id: 'doc1', namespace: ns(), width: 1, height: 1, layers: const []),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0607 ImageDocument accepts empty layers', () {
    final doc = ImageDocument(id: 'doc1', namespace: ns(), width: 64, height: 64, layers: const []);
    expect(doc.width, 64);
    expect(doc.layers, isEmpty);
  });

  test('L0607 ImageDocument rejects duplicate layer ids', () {
    final a = ImageLayer(id: 'L1', kind: LayerKind.image, name: 'A');
    final b = ImageLayer(id: 'L1', kind: LayerKind.text, name: 'B');
    expect(
      () => ImageDocument(id: 'doc1', namespace: ns(), width: 64, height: 64, layers: [a, b]),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0607 ImageDocument layer lookup throws for missing', () {
    final doc = ImageDocument(id: 'doc1', namespace: ns(), width: 64, height: 64, layers: const []);
    expect(() => doc.layer('nope'), throwsA(isA<StudioException>()));
  });

  test('L0607 LayerTransform defaults identity scale', () {
    const t = LayerTransform();
    expect(t.sx, 1);
    expect(t.sy, 1);
  });

  test('L0607 ColorGrade add accumulates exposure', () {
    const a = ColorGrade(exposure: 0.5);
    const b = ColorGrade(exposure: 0.25, inferred: true);
    final c = a.add(b);
    expect(c.exposure, 0.75);
    expect(c.inferred, isTrue);
  });

  test('L0607 LayerKind values are distinct', () {
    expect(LayerKind.image, isNot(LayerKind.mask));
  });
}
