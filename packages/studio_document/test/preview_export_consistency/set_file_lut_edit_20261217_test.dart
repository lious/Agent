import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

const _greenCube = '''
TITLE "all-green"
LUT_3D_SIZE 2
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
''';

const _redCube = '''
TITLE "all-red"
LUT_3D_SIZE 2
1.0 0.0 0.0
1.0 0.0 0.0
1.0 0.0 0.0
1.0 0.0 0.0
1.0 0.0 0.0
1.0 0.0 0.0
1.0 0.0 0.0
1.0 0.0 0.0
''';

ProjectDocument _fixture() {
  final d = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return ProjectDocument.fromJson(d);
}

void main() {
  var serial = 9000;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'filelut-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  test('SetFileLut writes inline cubeText as sequence fileLut', () {
    final before = _fixture();
    final after = edit(before, const SetFileLut(_greenCube));
    final effects = after.toJson()['effects'] as List;
    final lut = effects.where((e) => isS2FileLutEffectType('${e['type']}')).toList();
    expect(lut, hasLength(1));
    expect(lut.single['type'], 'fileLut');
    expect(lut.single['pluginVersion'], '1.0.0');
    expect(lut.single['owner']['kind'], 'sequence');
    expect(lut.single['owner']['id'], after.toJson()['sequences'][0]['id']);
    expect(lut.single['parameters']['cubeText'], _greenCube);
    expect(lut.single['parameters'].containsKey('path'), isFalse);
    expect(lut.single['keyframes'], isEmpty);
    expect((lut.single['extensions'] as Map).isEmpty, isTrue);
  });

  test('SetFileLut replaces previous sequence file LUT (single enabled)', () {
    var doc = edit(_fixture(), const SetFileLut(_greenCube));
    doc = edit(doc, const SetFileLut(_redCube));
    final lut = (doc.toJson()['effects'] as List)
        .where((e) => isS2FileLutEffectType('${e['type']}'))
        .toList();
    expect(lut, hasLength(1));
    expect(lut.single['parameters']['cubeText'], _redCube);
  });

  test('RemoveFileLut removes sequence file LUT', () {
    final withLut = edit(_fixture(), const SetFileLut(_greenCube));
    final id = (withLut.toJson()['effects'] as List)
        .singleWhere((e) => isS2FileLutEffectType('${e['type']}'))['id'] as String;
    final cleared = edit(withLut, RemoveFileLut(id));
    expect(
      (cleared.toJson()['effects'] as List)
          .where((e) => isS2FileLutEffectType('${e['type']}')),
      isEmpty,
    );
  });

  test('video track locked refuses FIELD_LOCKED; audio lock does not', () {
    final base = _fixture().toJson();
    final seq = base['sequences'][0] as Map;
    final tracks = (seq['tracks'] as List).cast<Map>();
    final video = tracks.firstWhere((t) => t['kind'] == 'video');
    video['locked'] = true;
    expect(
      () => edit(ProjectDocument.fromJson(base), const SetFileLut(_greenCube)),
      _code('FIELD_LOCKED'),
    );

    video['locked'] = false;
    Map? audio;
    for (final t in tracks) {
      if (t['kind'] == 'audio') audio = t;
    }
    if (audio != null) {
      audio['locked'] = true;
      final ok = edit(ProjectDocument.fromJson(base), const SetFileLut(_greenCube));
      expect(
        (ok.toJson()['effects'] as List)
            .where((e) => isS2FileLutEffectType('${e['type']}')),
        hasLength(1),
      );
    }
  });

  test('invalid cube refuses S2_LUT_CUBE_INVALID before write', () {
    expect(
      () => edit(_fixture(), const SetFileLut('LUT_1D_SIZE 2\n0 0 0\n')),
      _code('S2_LUT_CUBE_INVALID'),
    );
    final effects = _fixture().toJson()['effects'] as List;
    expect(
      effects.where((e) => isS2FileLutEffectType('${e['type']}')),
      isEmpty,
    );
  });
}
