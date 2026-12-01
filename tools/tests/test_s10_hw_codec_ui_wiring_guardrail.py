"""4.87 hardware codec port UI wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-hw-codec-ports-ui-wiring-v1'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '6e6cf49167ee1f581f4f144c37f6712bcdea49c6'
IO_IMPORT = re.compile(r"""import\s+['"]dart:io['"]""")
FROZEN = (
    'tools/tests/test_s10_hf_gated_download_channel.py',
    'tools/tests/test_s10_editor_ui_model_catalog_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_action_runner_wiring.py',
    'tools/tests/test_s10_editor_desktop_full_runtime_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_project_writeback_undo.py',
    'tools/tests/test_s10_editor_ui_model_pack_transfer_progress_uninstall.py',
    'tools/tests/test_s10_web_linux_build_walkthrough.py',
    'tools/tests/test_s10_ffmpeg_lgpl_hw_codec_ports.py',
    'tools/tests/test_s10_xd008_collab_edit_guardrail.py',
    'tools/tests/test_s10_subscription_billing_guardrail.py',
    'tools/tests/test_s10_cloud_api_cost_guards_guardrail.py',
    'tools/tests/test_s10_release_compliance_guardrail.py',
    'tools/tests/test_s10_audio_limiter_loudness_guardrail.py',
    'tools/tests/test_s10_i055_i18n_rtl_a11y_guardrail.py',
    'tools/tests/test_s10_i059_hdr_color_guardrail.py',
    'tools/tests/test_s10_i061_gltf_3d_preview_guardrail.py',
    'packages/studio_billing/lib/entitlement_ledger.dart',
    'packages/studio_billing/test/billing/entitlements/i053_entitlement_ledger_test.dart',
    'packages/studio_privacy/lib/privacy_service.dart',
    'packages/studio_privacy/test/privacy/delete_export/i054_permission_deletion_test.dart',
    'packages/studio_release_probe/lib/release_qualifier.dart',
    'packages/studio_release_probe/test/release/qualify/i058_release_qualify_test.dart',
    'packages/studio_audio_tools/lib/asr/transcription_job.dart',
    'packages/studio_audio_tools/lib/asr/whisper_cpp_runtime.dart',
    'packages/studio_downmix_probe/lib/downmix_admission.dart',
    'packages/studio_gateway/lib/callback_inbox.dart',
    'packages/studio_gateway/lib/gateway_ports.dart',
    'packages/studio_editor_ui/lib/l10n/accessibility_actions.dart',
    'packages/studio_editor_ui/lib/l10n/semantic_tree.dart',
    'packages/studio_editor_ui/test/accessibility/i055_accessibility_actions_test.dart',
    'packages/studio_editor_ui/test/accessibility/clip_layer_semantic_tree_test.dart',
    'packages/studio_color_effects/lib/color_effects.dart',
    'packages/studio_color_effects/test/color/hdr_export/i059_hdr_export_test.dart',
    'packages/studio_color_probe/lib/color_pipeline_admission.dart',
    'packages/studio_graphics_3d/lib/preview_3d_port.dart',
    'packages/studio_graphics_3d/test/graphics/gltf_preview/i061_gltf_preview_test.dart',
    'packages/studio_gltf_probe/lib/untrusted_resource.dart',
    'packages/studio_gltf_probe/lib/studio_gltf_probe.dart',
    'packages/studio_hw_codec_ports/lib/studio_hw_codec_ports.dart',
    'packages/studio_hw_codec_ports/lib/studio_hw_codec_ports_io.dart',
    'packages/studio_hw_codec_ports/lib/src/codes.dart',
    'packages/studio_hw_codec_ports/lib/src/policy.dart',
    'packages/studio_hw_codec_ports/lib/src/port.dart',
    'packages/studio_hw_codec_ports/lib/src/ledger.dart',
    'packages/studio_hw_codec_ports/lib/src/apple_bridge.dart',
    'packages/studio_hw_codec_ports/lib/src/android_bridge.dart',
    'packages/studio_hw_codec_ports/lib/src/windows_bridge.dart',
    'packages/studio_hw_codec_ports/lib/src/linux_bridge.dart',
    'packages/studio_hw_codec_ports/lib/src/linux_host_probe.dart',
    'packages/studio_hw_codec_ports/test/ffmpeg_lgpl_policy_test.dart',
    'packages/studio_hw_codec_ports/test/apple_videotoolbox_bridge_test.dart',
    'packages/studio_hw_codec_ports/test/android_mediacodec_bridge_test.dart',
    'packages/studio_hw_codec_ports/test/windows_d3d11_mf_bridge_test.dart',
    'packages/studio_hw_codec_ports/test/linux_vaapi_pipewire_bridge_test.dart',
    'packages/studio_hw_codec_ports/test/linux_ffmpeg_host_probe_test.dart',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def task(status, task_id):
    return next(item for item in status['tasks'] if item['id'] == task_id)


class HwCodecUiWiringGuardrailTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.xd = json.loads(
            (ROOT / 'docs/implementation/multidevice-status.json').read_text()
        )
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-hw-codec-ports-ui-wiring-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0370-s10-hw-codec-ports-ui-wiring.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.panel = (
            ROOT / 'packages/studio_editor_ui/lib/hw_codec_diagnostics_panel.dart'
        ).read_text()
        cls.web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        cls.demo = (ROOT / 'apps/studio_demo/lib/main.dart').read_text()
        cls.delegate = (
            ROOT / 'apps/studio_demo/lib/linux_hw_codec_probe_delegate.dart'
        ).read_text()
        cls.store = (ROOT / 'packages/studio_store/lib/studio_store.dart').read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.87')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0370')
        self.assertFalse(self.contract['dartIoImportedByWebSafePanel'])
        self.assertFalse(self.contract['dartIoImportedByWebApp'])
        self.assertFalse(self.contract['i016Claimed'])
        self.assertFalse(self.contract['i017Claimed'])
        self.assertFalse(self.contract['i018Claimed'])
        self.assertFalse(self.contract['i019Claimed'])
        self.assertFalse(self.contract['commercialCompliancePassed'])
        self.assertTrue(self.contract['requireLgplOnlyDefault'])
        self.assertTrue(self.contract['frozenHwCodecPortsUntouched'])
        self.assertEqual(self.contract['sqliteUserVersion'], 9)
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        for tid in ('I-016', 'I-017', 'I-018', 'I-019'):
            self.assertEqual(task(self.status, tid)['status'], 'planned')
        base_status = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        for tid in (
            'I-016',
            'I-017',
            'I-018',
            'I-019',
            'I-061',
            'V-026',
            'I-059',
            'V-006',
            'I-055',
            'V-024',
            'I-060',
            'I-053',
            'V-017',
            'V-025',
        ):
            self.assertEqual(
                task(self.status, tid)['remainingAcceptance'],
                task(base_status, tid)['remainingAcceptance'],
                tid,
            )
            self.assertEqual(
                task(self.status, tid)['status'],
                task(base_status, tid)['status'],
                tid,
            )

    def test_official_acceptance_and_license_untouched(self):
        blob = json.dumps(self.status, ensure_ascii=False)
        for tid in (
            'I-016',
            'I-017',
            'I-018',
            'I-019',
            'I-061',
            'V-026',
            'I-059',
            'V-006',
            'I-055',
            'V-017',
            'V-025',
            'V-024',
            'I-060',
        ):
            text = task(self.status, tid)['remainingAcceptance']
            self.assertIn(text, blob)
            self.assertIn(text, self.adr)
            self.assertIn(text, self.reviews)
        license_core = (
            ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        )
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        versions = [
            int(n) for n in re.findall(r'_db\.userVersion = (\d+)', self.store)
        ]
        self.assertEqual(max(versions), 9)
        self.assertNotIn('userVersion = 10', self.store)

    def test_web_safe_sources_and_protocol(self):
        self.assertIsNone(IO_IMPORT.search(self.panel), 'panel must not import dart:io')
        self.assertIsNone(IO_IMPORT.search(self.web), 'web app must not import dart:io')
        self.assertIn('HwCodecDiagnosticsPanel', self.panel)
        self.assertIn(
            'code-layer HW codec ports / I-016..I-019 remain planned',
            self.panel,
        )
        self.assertIn('HW_CODEC_GPL_FORBIDDEN', self.panel + self.adr)
        self.assertIn('requireLgplOnly', self.panel)
        self.assertIn('dev-only / non-commercial', self.panel)
        self.assertIn('commercialCompliancePassed => false', self.panel)
        self.assertIn('WebHwCodecProbeDelegate', self.web)
        self.assertIn('HwCodecDiagnosticsPanel(controller: _hwCodec!)', self.web)
        self.assertNotIn('studio_hw_codec_ports_io', self.web)
        self.assertNotIn('studio_hw_codec_ports_io', self.panel)
        self.assertIn('LinuxHwCodecProbeDelegate', self.demo)
        self.assertIn('studio_hw_codec_ports_io', self.delegate)
        foundation = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        self.assertIn(
            'HwCodecDiagnosticsPanel(controller: _hwCodec)',
            foundation,
        )
        self.assertIn('I-016', self.plan)
        self.assertIn('cpuFallback', self.plan)

    def test_frozen_guardrails_and_reviews(self):
        for rel in FROZEN:
            current = sha256(ROOT / rel)
            official = subprocess.check_output(
                ['git', 'show', f'{BASE}:{rel}'],
                cwd=ROOT,
            )
            self.assertEqual(current, hashlib.sha256(official).hexdigest(), rel)
        lowered = self.reviews.lower()
        self.assertIn('contract', lowered)
        self.assertIn('redline', lowered)
        self.assertIn('i-016', lowered)
        self.assertIn('hw_codec_gpl_forbidden', lowered)


if __name__ == '__main__':
    unittest.main()
