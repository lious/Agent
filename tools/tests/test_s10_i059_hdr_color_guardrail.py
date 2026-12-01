"""4.85 HDR color capability / tone-map wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-i059-hdr-color-capability-wiring-v1'
PKG = ROOT / 'packages/studio_color_hdr'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '18d0d167e8836d3fe0025b033b5a9792a1fc9ece'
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
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def task(status, task_id):
    return next(item for item in status['tasks'] if item['id'] == task_id)


class I059HdrColorGuardrailTests(unittest.TestCase):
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
            ROOT / 'docs/studio/spec/s10-i059-hdr-color-capability-wiring-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0368-s10-i059-hdr-color-capability-wiring.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.barrel = (PKG / 'lib/studio_color_hdr.dart').read_text()
        cls.store = (ROOT / 'packages/studio_store/lib/studio_store.dart').read_text()
        cls.panel = (
            ROOT / 'packages/studio_editor_ui/lib/hdr_color_capability_panel.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.85')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0368')
        self.assertFalse(self.contract['dartIoImportedByWebSafeBarrel'])
        self.assertFalse(self.contract['i059Claimed'])
        self.assertFalse(self.contract['v006Claimed'])
        self.assertFalse(self.contract['appearanceQualified'])
        self.assertFalse(self.contract['hdrDisplayVerifiedOnHostDefault'])
        self.assertTrue(self.contract['numericOnlyWithoutVerifiedDisplay'])
        self.assertTrue(self.contract['silentTonemapForbidden'])
        self.assertTrue(self.contract['frozenColorEffectsUntouched'])
        self.assertTrue(self.contract['frozenColorPipelineAdmissionUntouched'])
        self.assertEqual(self.contract['sqliteUserVersion'], 9)
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        self.assertEqual(task(self.status, 'I-059')['status'], 'planned')
        self.assertEqual(task(self.status, 'V-006')['status'], 'partial')
        base_status = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        for tid in (
            'I-059',
            'V-006',
            'I-055',
            'V-024',
            'I-060',
            'I-053',
            'I-009',
            'I-023',
            'V-017',
            'V-025',
        ):
            self.assertEqual(
                task(self.status, tid)['remainingAcceptance'],
                task(base_status, tid)['remainingAcceptance'],
                tid,
            )

    def test_official_acceptance_and_license_untouched(self):
        blob = json.dumps(self.status, ensure_ascii=False)
        for tid in ('I-059', 'V-006', 'I-055', 'V-017', 'V-025', 'V-024', 'I-060'):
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
        for path in (PKG / 'lib').rglob('*.dart'):
            self.assertIsNone(
                IO_IMPORT.search(path.read_text()),
                f'{path} must not import dart:io',
            )
        self.assertIsNone(IO_IMPORT.search(self.panel))
        self.assertIn('HdrColorCapabilityPanel', self.panel)
        self.assertIn(
            'code-layer numerical HDR / I-059 remains planned',
            self.panel,
        )
        self.assertIn('does not claim', self.barrel)
        self.assertIn('I-059', self.barrel)
        pipeline = (PKG / 'lib/src/pipeline.dart').read_text()
        self.assertIn('hdrTonemapConfirmationRequired', pipeline)
        self.assertIn('i059Claimed', pipeline)
        codes = (PKG / 'lib/src/codes.dart').read_text()
        self.assertIn('HDR_TONEMAP_CONFIRMATION_REQUIRED', codes)
        self.assertIn('ST 2084', self.plan)
        self.assertIn('BT.2390', self.plan)
        foundation = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        self.assertIn(
            'HdrColorCapabilityPanel(controller: _hdrColor)',
            foundation,
        )
        web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        self.assertIn(
            'HdrColorCapabilityPanel(controller: _hdrColor!)',
            web,
        )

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
        self.assertIn('tone-map', lowered)
        self.assertIn('redline', lowered)
        self.assertIn('i-059', lowered)
        self.assertIn('coloreffectspack', lowered)


if __name__ == '__main__':
    unittest.main()
