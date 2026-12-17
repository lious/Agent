import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

doc.ProjectDocument _docWithCaptions(
  String projectId, {
  String cueId = 'cue:export-fallback',
}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  raw['projectId'] = projectId;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  const captionTrackId = 'track-caption-fallback';
  tracks.add({
    'id': captionTrackId,
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });
  final cue = doc.CaptionCue(
    cueId,
    doc.TimeRange(doc.Q.of(0), doc.Q.of(1)),
    'Hello',
  );
  raw['captions'] = [cue.toProjectJson(captionTrackId)];
  return doc.ProjectDocument.fromJson(raw);
}

void main() {
  test(
    'bindExportClone fills captions from nleDocument when workbenchProgramDocument is null',
    () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      session.professional.bindNleDocument(_docWithCaptions('nle-with-caps'));
      // Simulate an unbound product getter (gap path).
      session.professional.workbenchProgramDocument = null;

      session.professional.bindExportCloneForExportStart();

      final clone = session.professional.exportTimelineClone;
      expect(clone, isNotNull);
      final snapshot = clone!.toNormalizedTimelineSnapshot();
      expect(
        snapshot.captionEntries,
        isNotEmpty,
        reason:
            'Export clone must not keep empty captions when nleDocument has '
            'cues and workbenchProgramDocument is unbound — otherwise native '
            'sampling hits S4_CAPTION_SNAPSHOT_MISMATCH.',
      );
      expect(snapshot.captionEntries.first['id'], 'cue:export-fallback');

      final frozen = session.professional.debugExportFixedProjectJson;
      expect(frozen, isNotNull);
      expect(frozen!['projectId'], 'nle-with-caps');
      expect((frozen['captions'] as List), isNotEmpty);
    },
  );

  test(
    'bindExportClone prefers workbenchProgramDocument over bare nle when both set',
    () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      session.professional.bindNleDocument(_docWithCaptions('nle-live'));
      final benchOnly =
          _docWithCaptions('bench-fixed', cueId: 'cue:from-bench');
      session.professional.workbenchProgramDocument = () => benchOnly;

      session.professional.bindExportCloneForExportStart();
      final snapshot = session.professional.exportTimelineClone!
          .toNormalizedTimelineSnapshot();
      expect(snapshot.captionEntries.first['id'], 'cue:from-bench');
      expect(
        session.professional.debugExportFixedProjectJson!['projectId'],
        'bench-fixed',
      );
    },
  );
}
