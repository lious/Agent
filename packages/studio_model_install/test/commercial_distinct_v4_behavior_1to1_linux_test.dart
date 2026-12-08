/// ADR 0608 — v4 1:1 BEHAVIOR coverage.
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_model_install.ModelMemoryAccount distinct product assert', () {
    final a=ModelMemoryAccount(weightsBytes: 1, kvBytes: 1, tempBufferBytes: 1, mediaPanelBytes: 1, fileSizeBytes: 99);
    expect(a.peakRamBytes, 4);
  });

}
