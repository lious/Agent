import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Task 7 S1 remaining: image Asset clips use streamId=null and empty
/// streams (I-008 / s4). TimelineVideoGraph must admit them into the
/// program compositor sampling path — not throw on stream lookup.
///
/// This does not claim product preview/export consistency.
ProjectDocument imageAssetTimeline() {
  final document =
      jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
          as Map<String, dynamic>;
  document['assets'][0]['kind'] = 'image';
  document['assets'][0]['streams'] = [];
  document['assets'][0]['name'] = 'still.png';
  final item = document['sequences'][0]['tracks'][0]['items'][0];
  item['source']['streamId'] = null;
  item['name'] = 'still.png';
  return ProjectDocument.fromJson(document);
}

void main() {
  test(
    'TimelineVideoGraph admits an image Asset clip with null streamId '
    'and samples the still asset (not a gap)',
    () {
      final doc = imageAssetTimeline();
      final graph = TimelineVideoGraph(doc);
      final point = graph.sample(Q.of(0));
      expect(point.isGap, isFalse);
      expect(point.assetId, doc.toJson()['assets'][0]['id']);
      expect(
        point.sourceTime,
        Q.fromJson(
          doc.toJson()['sequences'][0]['tracks'][0]['items'][0]['sourceRange']
              ['start'],
        ),
      );
    },
  );

  test(
    'an image Asset clip that incorrectly carries a streamId is refused '
    'as SOURCE_STREAM_MISMATCH, not a raw StateError',
    () {
      final document =
          jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
              as Map<String, dynamic>;
      document['assets'][0]['kind'] = 'image';
      document['assets'][0]['streams'] = [];
      document['sequences'][0]['tracks'][0]['items'][0]['source']['streamId'] =
          'ghost-stream';
      expect(
        () => TimelineVideoGraph(ProjectDocument.fromJson(document)),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'SOURCE_STREAM_MISMATCH',
          ),
        ),
      );
    },
  );
}
