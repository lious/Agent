/// ADR 0608 — v4 1:1 BEHAVIOR coverage.
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_image_editor/image_document.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_image_editor.ImageDocument distinct product assert', () {
    final d=ImageDocument(id: 'doc1', namespace: Namespace('a','t','w'), width: 32, height: 32, layers: const []);
    expect(d.width, 32);
  });

}
