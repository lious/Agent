import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Design 3.10 / user t552u: raise spatial FRAME_SIZE_LIMIT from 2048 to schema 8192.
void main() {
  ProjectDocument canvas(int width, int height) {
    final d = jsonDecode(
      File('fixtures/project/local-video.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    d['sequences'][0]['canvas']['width'] = width;
    d['sequences'][0]['canvas']['height'] = height;
    d['assets'][0]['streams'][0]['width'] = width;
    d['assets'][0]['streams'][0]['height'] = height;
    d['sequences'][0]['tracks'][0]['items'][0]['enabled'] = false;
    return ProjectDocument.fromJson(d);
  }

  test('TimelineVideoGraph admits 3840x2160 (no FRAME_SIZE_LIMIT)', () {
    final graph = TimelineVideoGraph(canvas(3840, 2160));
    expect([graph.previewWidth, graph.previewHeight], [3840, 2160]);
  });

  test('TimelineVideoGraph admits schema edge 8192', () {
    final graph = TimelineVideoGraph(canvas(8192, 4320));
    expect([graph.previewWidth, graph.previewHeight], [8192, 4320]);
  });

  test('schema canvas max stays 8192; document rejects 8193 before graph', () {
    // Schema maximum is unchanged at 8192. Above that fails SCHEMA_RANGE at
    // ProjectDocument.fromJson; TimelineVideoGraph keeps a matching 8192 guard.
    expect(
      () => canvas(8193, 2160),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'SCHEMA_RANGE',
        ),
      ),
    );
  });
}
