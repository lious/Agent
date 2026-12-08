import 'package:studio_color_probe/studio_color_probe.dart';
import 'package:test/test.dart';

void main() {
  test('L0607 ColorPipelineAdmission constructs with SDR metadata', () {
    final a = ColorPipelineAdmission(
      originalHash: 'a' * 64,
      metadata: const ColorMetadata(
        transfer: TransferFunction.sdr,
        primaries: ColorPrimaries.bt709,
        range: SampleRange.full,
      ),
    );
    expect(a, isNotNull);
  });

  test('L0607 ColorPipelineAdmission display defaults numeric SDR', () {
    final a = ColorPipelineAdmission(
      originalHash: 'b' * 64,
      metadata: const ColorMetadata(
        transfer: TransferFunction.sdr,
        primaries: ColorPrimaries.bt709,
        range: SampleRange.limited,
      ),
    );
    expect(a.display, DisplayKind.sdrNumericOnly);
  });
}
