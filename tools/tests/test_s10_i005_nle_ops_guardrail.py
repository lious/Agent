"""4.88 additive I-005 NLE edit-algebra checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-i005-nle-edit-algebra-ops-v1'
PKG = ROOT / 'packages/studio_nle_ops'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
I005_RA_SHA = (
    '020aac0478a449aee3edbd844c804b66ed04b5590dda87e711a957bd47295177'
)
BASE = '32f66f53bf2066ebcf83baa4532124da7b8005d7'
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
    'tools/tests/test_s10_hw_codec_ui_wiring_guardrail.py',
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
    'packages/studio_document/lib/edit_algebra.dart',
    'packages/studio_document/lib/insert.dart',
    'packages/studio_document/lib/overwrite.dart',
    'packages/studio_document/lib/ripple.dart',
    'packages/studio_document/lib/clipboard.dart',
    'packages/studio_document/lib/retime.dart',
    'packages/studio_document/test/edit_algebra_test.dart',
    'packages/studio_document/test/insert_test.dart',
    'packages/studio_document/test/overwrite_test.dart',
    'packages/studio_document/test/field_invert_slip_roll_slide_test.dart',
    'packages/studio_document/test/i005_random_undo_slip_roll_slide_test.dart',
    'packages/studio_document/test/i005_off_frame_grid_link_offset_test.dart',
    'packages/studio_document/test/i005_locked_members_negative_range_test.dart',
    'packages/studio_document/test/nle/i005_add_track_test.dart',
    'packages/studio_varispeed_probe/lib/varispeed_admission.dart',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def task(status, task_id):
    return next(item for item in status['tasks'] if item['id'] == task_id)


class I005NleOpsGuardrailTests(unittest.TestCase):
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
            ROOT / 'docs/studio/spec/s10-i005-nle-edit-algebra-ops-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0371-s10-i005-nle-edit-algebra-ops.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.barrel = (PKG / 'lib/studio_nle_ops.dart').read_text()
        cls.engine = (PKG / 'lib/src/engine.dart').read_text()
        cls.ops = (PKG / 'lib/src/ops.dart').read_text()
        cls.store = (
            ROOT / 'packages/studio_store/lib/studio_store.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.88')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0371')
        self.assertFalse(self.contract['dartIoImportedByWebSafeBarrel'])
        self.assertFalse(self.contract['i005Claimed'])
        self.assertFalse(self.contract['i004AttachOpened'])
        self.assertFalse(self.contract['i007Claimed'])
        self.assertFalse(self.contract['trimPlannerInvented'])
        self.assertFalse(self.contract['planGraphInvented'])
        self.assertTrue(self.contract['frozenI005CoreUntouched'])
        self.assertEqual(self.contract['sqliteUserVersion'], 9)
        self.assertEqual(self.contract['remainingAcceptanceSha256'], I005_RA_SHA)
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        self.assertEqual(task(self.status, 'I-005')['status'], 'partial')
        self.assertEqual(
            hashlib.sha256(
                task(self.status, 'I-005')['remainingAcceptance'].encode()
            ).hexdigest(),
            I005_RA_SHA,
        )
        base_status = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        for tid in (
            'I-005',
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
            'I-004',
            'I-007',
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
            'I-005',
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
        for path in (PKG / 'lib').rglob('*.dart'):
            self.assertIsNone(
                IO_IMPORT.search(path.read_text()),
                f'{path} must not import dart:io',
            )
        joined = self.barrel + self.engine + self.ops
        self.assertNotIn('class TrimPlanner', joined)
        self.assertNotIn('class PlanGraph', joined)
        self.assertIn('does not invent TrimPlanner', self.barrel)
        self.assertIn('InsertClip', self.ops)
        self.assertIn('OverwriteClip', self.ops)
        self.assertIn('ThreePointEdit', self.ops)
        self.assertIn('LiftRange', self.ops)
        self.assertIn('ExtractRange', self.ops)
        self.assertIn('RateStretch', self.ops)
        self.assertIn('NleBatch', self.ops)
        self.assertIn('CLIP_MEDIA_BOUNDS_EXCEEDED', self.plan)
        self.assertIn('SYNC_LOCK_VIOLATION', self.ops + (PKG / 'lib/src/codes.dart').read_text())
        self.assertIn('i005Claimed => false', self.engine)
        self.assertTrue(self.engine.startswith('/// Pure NLE algebra') or 'dart:io' not in self.engine.split('library;')[0])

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
        self.assertIn('i-005', lowered)
        self.assertIn('trimplanner', lowered)
        self.assertIn('plangraph', lowered)


if __name__ == '__main__':
    unittest.main()
