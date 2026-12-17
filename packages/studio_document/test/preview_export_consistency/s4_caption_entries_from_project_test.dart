import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  test('captionEntriesFromProjectJson copies cue id/text/timelineRange maps', () {
    final entries = captionEntriesFromProjectJson({
      'captions': [
        {
          'id': 'c1',
          'text': 'Hello',
          'timelineRange': {
            'start': {'n': '0', 'd': 1},
            'duration': {'n': '1', 'd': 1},
          },
          'trackId': 'cap',
        },
      ],
    });
    expect(entries, hasLength(1));
    expect(entries.single['id'], 'c1');
    expect(entries.single['text'], 'Hello');
    expect(entries.single['timelineRange'], isA<Map>());
    // Independent copy — mutating project must not mutate entries.
    (entries.single as Map)['text'] = 'changed';
    expect(
      captionEntriesFromProjectJson({
        'captions': [
          {
            'id': 'c1',
            'text': 'Hello',
            'timelineRange': {
              'start': {'n': '0', 'd': 1},
              'duration': {'n': '1', 'd': 1},
            },
          },
        ],
      }).single['text'],
      'Hello',
    );
  });

  test('captionEntriesFromProjectJson empty when captions missing or empty', () {
    expect(captionEntriesFromProjectJson({}), isEmpty);
    expect(captionEntriesFromProjectJson({'captions': []}), isEmpty);
  });
}
