import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('L0607 ModelMemoryAccount peak excludes file size', () {
    final a = ModelMemoryAccount(
      weightsBytes: 100,
      kvBytes: 20,
      tempBufferBytes: 5,
      mediaPanelBytes: 7,
      fileSizeBytes: 9999,
    );
    expect(a.peakRamBytes, 132);
    expect(a.peakRamBytes, isNot(a.fileSizeBytes));
  });

  test('L0607 ModelMemoryAccount rejects negative component', () {
    expect(
      () => ModelMemoryAccount(
        weightsBytes: -1,
        kvBytes: 0,
        tempBufferBytes: 0,
        mediaPanelBytes: 0,
        fileSizeBytes: 0,
      ),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0607 official pack id constants are distinct', () {
    final ids = {
      packMobilesamVitT,
      packKokoro82m,
      packQwen317b,
      packWhisperBase,
      packDemucsHtdemucs,
    };
    expect(ids.length, 5);
    for (final id in ids) {
      expect(id, contains('@'));
    }
  });
}
