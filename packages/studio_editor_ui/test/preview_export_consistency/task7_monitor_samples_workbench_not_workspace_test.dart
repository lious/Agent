import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

import '../professional/project_fixture.dart';
import '../support/fake_program_yuv420.dart';

doc.ProjectDocument _docWithId(String projectId, {int fpsN = 30, int fpsD = 1}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  raw['projectId'] = projectId;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['frameRate'] = {'n': fpsN, 'd': fpsD};
  return doc.ProjectDocument.fromJson(raw);
}

void main() {
  testWidgets(
    'monitor samples workbench nleDocument when it differs from workspace project',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1100);
      tester.view.devicePixelRatio = 1;
      await tester.binding.setSurfaceSize(const Size(1600, 1100));
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Timeline chrome may overflow in the test surface; ignore that paint
      // error so we can assert compose-document binding.
      final oldOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('A RenderFlex overflowed')) {
          return;
        }
        oldOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = oldOnError);

      final workbenchDoc = _docWithId('workbench-timeline-A', fpsN: 24);
      final workspaceDoc = _docWithId('workspace-openDemo-B', fpsN: 30);

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.bindNleDocument(workbenchDoc);

      String? sampledProjectId;
      int? sampledDelivery;
      final compositor = S1ProgramCompositor(
        canvasWidth: 32,
        canvasHeight: 18,
        nativeFrameSource: (input) {
          sampledProjectId = session.professional.liveProgramDocument
              ?.call()
              .toJson()['projectId'] as String?;
          sampledDelivery = input.deliveryFrameIndex;
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'wb-${input.deliveryFrameIndex}',
            ),
            width: 32,
            height: 18,
            rgba: Uint8List(32 * 18 * 4),
          );
        },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

      // Distinct workspace project exists but must not drive the monitor.
      expect(workspaceDoc.toJson()['projectId'], 'workspace-openDemo-B');

      await tester.pumpWidget(
        StudioDesktopShellApp(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
          interactionOverride: DesktopInteractionPlatform.linux,
          session: session,
          initialWidth: 1600,
          initialRoute: StudioDesktopRoute.workbench,
          renderExecutor: const UnavailableRenderExecutor(
            reason: 'workbench-vs-workspace monitor test',
          ),
          programCompositor: compositor,
          // Prior product bug: pass workspace.current here. Shell must rebind
          // to the workbench session timeline instead of keeping this.
          liveProgramDocument: () => workspaceDoc,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('program-compositor-frame')), findsOneWidget);

      final live = session.professional.liveProgramDocument?.call();
      expect(live, isNotNull);
      expect(
        live!.toJson()['projectId'],
        'workbench-timeline-A',
        reason:
            'Monitor/live compose must sample workbench session nleDocument, '
            'not StudioWorkspace.current / openDemo.',
      );
      expect(live.toJson()['projectId'], isNot('workspace-openDemo-B'));

      expect(session.professional.sequenceFrameRate.numerator, 24);
      expect(session.professional.sequenceFrameRate.denominator, 1);

      // First integer microsecond on or after frameTime(1) = 1/24 s.
      // 1_000_000 ~/ 24 = 41666 is still inside delivery frame 0 under
      // rational floor (41666 * 24 / 1_000_000 < 1). 41667 is frame 1.
      session.scrubTo((1000000 / 24).ceil());
      await tester.pumpAndSettle();
      expect(
        sampledDelivery,
        1,
        reason:
            'Monitor deliveryFrameIndex must use sequence frameRate (24), '
            'not hard-coded 33333µs (30fps).',
      );
      expect(sampledProjectId, 'workbench-timeline-A');
    },
  );
}
