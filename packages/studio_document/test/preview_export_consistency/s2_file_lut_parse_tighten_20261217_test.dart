import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

const _okCube = '''
TITLE "ok"
LUT_3D_SIZE 2
DOMAIN_MIN 0.0 0.0 0.0
DOMAIN_MAX 1.0 1.0 1.0
0 0 0
1 0 0
0 1 0
1 1 0
0 0 1
1 0 1
0 1 1
1 1 1
''';

void main() {
  test('accepts valid 3D cube with default DOMAIN', () {
    final lut = S2FileLut3d.parseCubeText(_okCube);
    expect(lut.size, 2);
    expect(lut.table.length, 2 * 2 * 2 * 3);
  });

  test('rejects LUT_1D_SIZE', () {
    expect(
      () => S2FileLut3d.parseCubeText('LUT_1D_SIZE 2\n0 0 0\n'),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });

  test('rejects size outside 2..65', () {
    expect(
      () => S2FileLut3d.parseCubeText('LUT_3D_SIZE 1\n0 0 0\n'),
      _code('S2_LUT_CUBE_INVALID'),
    );
    expect(
      () => S2FileLut3d.parseCubeText('LUT_3D_SIZE 66\n'),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });

  test('rejects non-default DOMAIN', () {
    expect(
      () => S2FileLut3d.parseCubeText(
        'LUT_3D_SIZE 2\nDOMAIN_MIN 0.1 0 0\nDOMAIN_MAX 1 1 1\n'
        '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
      ),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });

  test('rejects unknown keyword lines', () {
    expect(
      () => S2FileLut3d.parseCubeText(
        'LUT_3D_SIZE 2\nFOO BAR\n'
        '0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
      ),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });

  test('rejects rows with more than 3 columns', () {
    expect(
      () => S2FileLut3d.parseCubeText(
        'LUT_3D_SIZE 2\n'
        '0 0 0 9\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
      ),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });

  test('rejects NaN and Infinity', () {
    expect(
      () => S2FileLut3d.parseCubeText(
        'LUT_3D_SIZE 2\n'
        'NaN 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
      ),
      _code('S2_LUT_CUBE_INVALID'),
    );
    expect(
      () => S2FileLut3d.parseCubeText(
        'LUT_3D_SIZE 2\n'
        'inf 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
      ),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });

  test('rejects empty as UNAVAILABLE; write maxLength INVALID', () {
    expect(() => S2FileLut3d.parseCubeText(''), _code('S2_LUT_CUBE_UNAVAILABLE'));
    expect(
      () => validateS2FileLutCubeTextForWrite(null),
      _code('S2_LUT_CUBE_UNAVAILABLE'),
    );
    final huge = 'LUT_3D_SIZE 2\n' + ('0 0 0\n' * 8) + ('x' * (kS2FileLutCubeTextMaxLength));
    expect(
      () => validateS2FileLutCubeTextForWrite(huge),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });

  test('rejects wrong table length', () {
    expect(
      () => S2FileLut3d.parseCubeText('LUT_3D_SIZE 2\n0 0 0\n'),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });
}
