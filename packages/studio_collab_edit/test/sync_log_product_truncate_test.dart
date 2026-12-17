import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:test/test.dart';

void main() {
  test('play event log truncates at soft limit and later catch-up returns snapshot',
      () {
    final book = CollabLedger(
      namespace: 'n',
      projectId: 'p',
      syncLogSoftLimit: 3,
    );
    for (var i = 0; i < 3; i++) {
      book.notePlayEvent(playEventId: 'play-$i', scope: 'public');
    }
    expect(book.syncLog.lowestSeq, greaterThan(1));
    final page = book.syncLog.catchUp(
      sinceSeq: 0,
      visibleToRequester: (_) => true,
    );
    expect(
      page.events.any((e) => e['type'] == 'sync.snapshot') ||
          page.snapshotRef != null,
      isTrue,
    );
  });

  test('default soft limit is 10000', () {
    final book = CollabLedger(namespace: 'n', projectId: 'p');
    expect(book.syncLogSoftLimit, 10000);
  });
}
