import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

import '../professional/project_fixture.dart';

doc.ProjectDocument _docWithId(String projectId, {int fpsN = 30, int fpsD = 1}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  raw['projectId'] = projectId;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['frameRate'] = {'n': fpsN, 'd': fpsD};
  return doc.ProjectDocument.fromJson(raw);
}

void main() {
  test(
    'export freeze samples workbench timeline at start, not workspace or later live',
    () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      final workbenchAtStart = _docWithId('export-clone-fixed-A', fpsN: 24);
      final workspaceDoc = _docWithId('workspace-openDemo-B', fpsN: 30);
      final workbenchAfter = _docWithId('workbench-edited-C', fpsN: 25);

      session.professional.bindNleDocument(workbenchAtStart);
      // Prior product bug: liveProgramDocument pointed at workspace.current.
      session.professional.liveProgramDocument = () => workspaceDoc;

      session.professional.bindExportCloneForExportStart();

      final frozen = session.professional.debugExportFixedProjectJson;
      expect(
        frozen,
        isNotNull,
        reason: 'Export start must freeze a ProjectDocument for S1 compose',
      );
      expect(
        frozen!['projectId'],
        'export-clone-fixed-A',
        reason:
            'Export must freeze the workbench/export-clone timeline at task '
            'start, not StudioWorkspace.current.',
      );
      expect(frozen['projectId'], isNot('workspace-openDemo-B'));

      final seq = (frozen['sequences'] as List).first as Map;
      expect(
        seq['frameRate'],
        {'n': 24, 'd': 1},
        reason: 'Frozen export document must carry sequence frameRate, not 30',
      );

      // Live workbench changes after export task fixed the clone.
      session.professional.bindNleDocument(workbenchAfter);
      expect(
        session.professional.nleDocument.toJson()['projectId'],
        'workbench-edited-C',
      );

      expect(
        session.professional.debugExportFixedProjectJson!['projectId'],
        'export-clone-fixed-A',
        reason: 'In-progress export must keep task-fixed clone, not follow live',
      );
      expect(
        session.professional
            .debugExportComposeSnapshot()
            .fixedProjectJson!['projectId'],
        'export-clone-fixed-A',
      );
    },
  );

  test('nleDocument writes sequenceFrameRate, not hard-coded 30', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    // Bind a 24fps document so clip ranges are already on that grid, then
    // bump sequenceFrameRate and confirm the getter writes it (not 30).
    session.professional.bindNleDocument(
      _docWithId('fps-write-check', fpsN: 24),
    );
    expect(session.professional.sequenceFrameRate.numerator, 24);
    session.professional.sequenceFrameRate = FrameRate.pal25;
    final seq =
        (session.professional.nleDocument.toJson()['sequences'] as List).first
            as Map;
    expect(
      seq['frameRate'],
      {'n': 25, 'd': 1},
      reason:
          'professional_nle_adapter must not overwrite sequence frameRate '
          'with hard-coded 30 when sequenceFrameRate is 25',
    );
  });
}
