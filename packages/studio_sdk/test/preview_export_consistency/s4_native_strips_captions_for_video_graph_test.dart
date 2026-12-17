import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Video-sample path must strip captions before TimelineVideoGraph; compositor
/// draws them afterward. Not a silent product drop.
void main() {
  test(
    'projectDocumentJsonWithoutCaptionsForVideoGraph clears captions only',
    () {
      final raw = <String, dynamic>{
        'captions': [
          {
            'id': 'c1',
            'text': 'drawn-later',
            'timelineRange': {
              'start': {'n': '0', 'd': 1},
              'duration': {'n': '1', 'd': 1},
            },
          },
        ],
        'other': 1,
      };
      final stripped = projectDocumentJsonWithoutCaptionsForVideoGraph(raw);
      expect(stripped['captions'], isEmpty);
      expect(stripped['other'], 1);
      expect((raw['captions'] as List).length, 1);
    },
  );
}
