import 'dart:convert';
import 'dart:io';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  test(
    'requireLocalEditingWritable admits non-empty fontRefs and defaultFontRef',
    () {
      final baseline = ProjectDocument.fromJson(
        jsonDecode(
              File('fixtures/project/local-video.json').readAsStringSync(),
            )
            as Map<String, dynamic>,
      );
      final d = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(baseline.toJson())) as Map,
      );
      d['fontRefs'] = [
        {
          'id': 'font-product',
          'family': 'Latin Primary',
          'style': 'Regular',
          'hash':
              'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'licenseRef': null,
          'embedAllowed': true,
          'fallbackFamilies': <String>[],
        },
      ];
      d['defaultFontRef'] = 'font-product';
      expect(
        () => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
        returnsNormally,
        reason: 'design 3.11 item 5: fontRefs/defaultFontRef no longer refuse',
      );
    },
  );
}
