import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

import '../professional/project_fixture.dart';

doc.ProjectDocument _docWithId(String projectId) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  raw['projectId'] = projectId;
  return doc.ProjectDocument.fromJson(raw);
}

Map<String, dynamic> _pinnedTimeline(RenderJob job) {
  final raw = job.pinnedParameters['exportCloneTaskFixedTimeline'];
  expect(raw, isNotNull);
  return Map<String, dynamic>.from(jsonDecode(raw!) as Map);
}

void main() {
  test(
    'a later enqueue does not replace the export clone pinned on an earlier job',
    () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      session.professional.bindNleDocument(_docWithId('job-a-project'));
      session.professional.includeEmbeddedAudioInProgramAudio = true;
      session.professional.limiterChoice = const doc.ProgramLimiterChoice(
        enabled: true,
      );
      final idA = session.professional.enqueue(ExportPreset.h264);

      session.professional.bindNleDocument(_docWithId('job-b-project'));
      session.professional.includeEmbeddedAudioInProgramAudio = false;
      session.professional.limiterChoice = const doc.ProgramLimiterChoice(
        enabled: false,
      );
      final idB = session.professional.enqueue(ExportPreset.h264);

      final jobA = session.professional.queue.job(idA)!;
      final jobB = session.professional.queue.job(idB)!;
      final pinnedA = _pinnedTimeline(jobA);
      final pinnedB = _pinnedTimeline(jobB);

      expect(
        (pinnedA['projectDocument'] as Map)['projectId'],
        'job-a-project',
      );
      expect(
        (pinnedB['projectDocument'] as Map)['projectId'],
        'job-b-project',
      );
      expect(pinnedA['includeEmbeddedAudioInProgramAudio'], isTrue);
      expect(pinnedB['includeEmbeddedAudioInProgramAudio'], isFalse);
      expect((pinnedA['limiterChoice'] as Map)['enabled'], isTrue);
      expect((pinnedB['limiterChoice'] as Map)['enabled'], isFalse);

      // Controller holds only the latest clone. The earlier job must not
      // follow that replacement.
      final latest = session.professional.exportTimelineClone!
          .taskFixedContent!
          .timeline;
      expect(
        (latest['projectDocument'] as Map)['projectId'],
        'job-b-project',
      );

      final snapA = session.professional.debugExportComposeSnapshot(jobA);
      final snapB = session.professional.debugExportComposeSnapshot(jobB);
      expect(snapA.fixedProjectJson!['projectId'], 'job-a-project');
      expect(snapB.fixedProjectJson!['projectId'], 'job-b-project');
      expect(snapA.includeEmbeddedAudioInProgramAudio, isTrue);
      expect(snapB.includeEmbeddedAudioInProgramAudio, isFalse);
    },
  );
}
