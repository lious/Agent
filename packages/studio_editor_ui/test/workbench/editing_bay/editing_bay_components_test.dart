import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/cloud_jobs_quota_panel.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/hdr_color_capability_panel.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/preview_3d_panel.dart';
import 'package:studio_editor_ui/qa_erase_workbench_panel.dart';
import 'package:studio_editor_ui/release_compliance_panel.dart';
import 'package:studio_editor_ui/subscription_paywall.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets(
    'honesty frame keeps child keys and copy and announces a status label',
    (tester) async {
      await tester.pumpWidget(
        _host(
          EditingBayTheme.wrap(
            child: const EditingBayHonestyFrame(
              status: EditingBayStatus.warn,
              child: ListTile(
                key: Key('probe-honesty'),
                title: Text('simulated / not connected to live store'),
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('probe-honesty')), findsOneWidget);
      expect(
        find.text('simulated / not connected to live store'),
        findsOneWidget,
      );
      expect(find.text(EditingBayStatus.warn.label), findsOneWidget);
      expect(
        tester.widget<ListTile>(find.byKey(const Key('probe-honesty'))).title,
        isA<Text>(),
      );
    },
  );

  testWidgets('parameter row, metric bar, and section title stay accessible', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        EditingBayTheme.wrap(
          child: const Column(
            children: [
              EditingBaySectionTitle('Quota'),
              EditingBayParameterRow(label: 'Credits', value: '75 / 100'),
              EditingBayMetricBar(
                label: 'Budget used',
                value: 0.25,
                status: EditingBayStatus.ok,
              ),
              EditingBayActionButton(label: 'Confirm', onPressed: null),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Quota'), findsOneWidget);
    expect(find.text('Credits'), findsOneWidget);
    expect(find.text('75 / 100'), findsOneWidget);
    expect(find.text('OK · 25%'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
  });

  testWidgets(
    'all twelve official panels keep their keys, titles, and honesty copy',
    (tester) async {
      final catalog = EditorModelCatalogController();
      addTearDown(catalog.dispose);
      final ai = EditorAiActionController(catalog: catalog);
      addTearDown(ai.dispose);
      final collab = EditorCollabEditController(
        port: ProjectCommandCollabPort(
          MemoryProjectCommandPort(
            ProjectDocument.empty(
              namespace: Namespace('studio', 'local', 'test'),
              projectId: 'demo-project',
              title: 'Untitled',
            ),
          ),
        ),
        deviceId: 'linux-desktop',
      );
      addTearDown(collab.dispose);
      final subscription = EditorSubscriptionController();
      addTearDown(subscription.dispose);
      final cloud = EditorCloudGatewayController();
      addTearDown(cloud.dispose);
      final compliance = EditorComplianceController();
      addTearDown(compliance.dispose);
      final loudness = EditorLoudnessMeterController();
      addTearDown(loudness.dispose);
      final locale = EditorLocaleA11yController();
      addTearDown(locale.dispose);
      final hdr = EditorHdrColorController();
      addTearDown(hdr.dispose);
      final preview = EditorPreview3DController();
      addTearDown(preview.dispose);
      final hw = EditorHwCodecController();
      addTearDown(hw.dispose);
      final qa = EditorQaLoopController();
      addTearDown(qa.dispose);
      final erase = EditorEraseSessionController();
      addTearDown(erase.dispose);

      await tester.pumpWidget(
        _host(
          Column(
            children: [
              ModelPackManagerPanel(controller: catalog),
              AiWorkbenchActionPanel(controller: ai),
              CollabEditPanel(controller: collab),
              SubscriptionPaywallPanel(controller: subscription),
              CloudJobsQuotaPanel(controller: cloud),
              ReleaseCompliancePanel(controller: compliance),
              AudioLoudnessLimiterPanel(controller: loudness),
              LocaleAccessibilityPanel(controller: locale),
              HdrColorCapabilityPanel(controller: hdr),
              Preview3DPanel(controller: preview),
              HwCodecDiagnosticsPanel(controller: hw),
              QaAndEraseWorkbenchPanel(qa: qa, erase: erase),
            ],
          ),
        ),
      );

      for (final panel in EditingBayPanelId.values) {
        expect(
          find.byKey(Key(panel.panelKey)),
          findsOneWidget,
          reason: panel.panelKey,
        );
        expect(find.byIcon(panel.icon), findsOneWidget, reason: panel.name);
      }

      // Open tiles that hide honesty copy until expanded.
      for (final panel in EditingBayPanelId.values) {
        await tester.ensureVisible(find.byKey(Key(panel.panelKey)));
        await tester.tap(find.byKey(Key(panel.panelKey)));
        await tester.pumpAndSettle();
      }

      expect(
        find.byKey(const Key('model-pack-license-banner')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('ai-action-license-banner')), findsOneWidget);
      expect(
        find.byKey(const Key('subscription-simulated-badge')),
        findsOneWidget,
      );
      expect(
        find.text('simulated / not connected to live store'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('cloud-simulated-badge')), findsOneWidget);
      expect(
        find.byKey(const Key('compliance-preflight-badge')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('loudness-dsp-badge')), findsOneWidget);
      expect(find.byKey(const Key('i055-honesty-badge')), findsOneWidget);
      expect(find.byKey(const Key('i059-honesty-badge')), findsOneWidget);
      expect(
        find.text('code-layer numerical HDR / I-059 remains planned'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('i061-honesty-badge')), findsOneWidget);
      expect(
        find.text('code-layer 3D preview / I-061 remains planned'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('hw-codec-honesty-badge')), findsOneWidget);
      expect(find.byKey(const Key('qa-erase-honesty-badge')), findsOneWidget);
      expect(
        find.text(
          'code-layer QA & erase wiring / I-035 planned, I-045 partial',
        ),
        findsOneWidget,
      );
    },
  );
}
