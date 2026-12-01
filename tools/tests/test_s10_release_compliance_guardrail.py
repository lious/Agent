"""4.82 store-release compliance / crash-port wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-store-release-compliance-crash-ports-v1'
PKG = ROOT / 'packages/studio_release_compliance'
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
V025_RA = (
    '已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；'
    '同hash同参数付费解析≤1；删除后命中=0。'
)
V022_RA = (
    '重复receipt发放=1次；撤销后不新发额度；'
    '隐私声明与网络追踪一致；未获得账号/沙盒的测试留unvalidated，不伪填通过。'
)
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = 'f95fafb3a3489420b92ae476e245214e6ccabb82'
IO_IMPORT = re.compile(r'''import\s+['"]dart:io['"]''')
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
    'packages/studio_billing/lib/entitlement_ledger.dart',
    'packages/studio_billing/test/billing/entitlements/i053_entitlement_ledger_test.dart',
    'packages/studio_privacy/lib/privacy_service.dart',
    'packages/studio_privacy/test/privacy/delete_export/i054_permission_deletion_test.dart',
    'packages/studio_release_probe/lib/release_qualifier.dart',
    'packages/studio_release_probe/test/release/qualify/i058_release_qualify_test.dart',
    'packages/studio_audio_tools/lib/asr/transcription_job.dart',
    'packages/studio_audio_tools/lib/asr/whisper_cpp_runtime.dart',
    'packages/studio_gateway/lib/callback_inbox.dart',
    'packages/studio_gateway/lib/gateway_ports.dart',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def task(status, task_id):
    return next(item for item in status['tasks'] if item['id'] == task_id)


class ReleaseComplianceGuardrailTests(unittest.TestCase):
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
            ROOT / 'docs/studio/spec/s10-store-release-compliance-crash-ports-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0365-s10-store-release-compliance-crash-ports.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.barrel = (PKG / 'lib/studio_release_compliance.dart').read_text()
        cls.store = (ROOT / 'packages/studio_store/lib/studio_store.dart').read_text()
        cls.panel = (
            ROOT / 'packages/studio_editor_ui/lib/release_compliance_panel.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.82')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0365')
        self.assertFalse(self.contract['dartIoImportedByWebSafeBarrel'])
        self.assertFalse(self.contract['v022Claimed'])
        self.assertFalse(self.contract['storeReviewPassed'])
        self.assertFalse(self.contract['liveStoreSubmitted'])
        self.assertFalse(self.contract['liveVendorConnected'])
        self.assertEqual(self.contract['networkRequestCount'], 0)
        self.assertFalse(self.contract['crashTelemetryOptInDefault'])
        self.assertTrue(self.contract['commercialRiskBlocksStorePass'])
        self.assertEqual(self.contract['sqliteUserVersion'], 9)
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        self.assertEqual(task(self.status, 'V-022')['status'], 'blocked')
        self.assertEqual(task(self.status, 'I-053')['status'], 'partial')
        self.assertEqual(task(self.status, 'I-058')['status'], 'partial')
        base_status = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        for tid in ('V-022', 'V-019', 'V-021', 'I-053', 'I-058', 'V-017', 'V-025'):
            self.assertEqual(
                task(self.status, tid)['remainingAcceptance'],
                task(base_status, tid)['remainingAcceptance'],
                tid,
            )
        self.assertEqual(task(self.status, 'V-022')['remainingAcceptance'], V022_RA)

    def test_official_acceptance_and_license_untouched(self):
        blob = json.dumps(self.status, ensure_ascii=False)
        self.assertIn(V017_RA, blob)
        self.assertIn(V025_RA, blob)
        self.assertIn(V022_RA, blob)
        self.assertIn(V017_RA, self.adr)
        self.assertIn(V025_RA, self.adr)
        self.assertIn(V022_RA, self.adr)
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
        self.assertIn('ReleaseCompliancePanel', self.panel)
        self.assertIn(
            'code-layer preflight / not submitted to live stores',
            self.panel,
        )
        codes = (PKG / 'lib/src/codes.dart').read_text()
        for name in (
            'PRIVACY_UNDECLARED_CAPABILITY',
            'STORE_ENTITLEMENT_MISMATCH',
            'STORE_COMPLIANCE_UNVERIFIED_IN_STORE',
            'COMMERCIAL_RISK_BLOCKS_STORE_PASS',
        ):
            self.assertIn(name, codes)
        self.assertIn('does not claim V-022', self.barrel)
        self.assertIn('PRIVACY_UNDECLARED_CAPABILITY', self.plan)
        qualifier = (
            ROOT / 'packages/studio_release_probe/lib/release_qualifier.dart'
        ).read_text()
        self.assertIn('V022_GATE_UNMET', qualifier)
        self.assertIn('v022Claimed', qualifier)
        coordinator = (PKG / 'lib/src/coordinator.dart').read_text()
        self.assertIn('v022Claimed', coordinator)
        foundation = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        self.assertIn(
            'ReleaseCompliancePanel(controller: _compliance)',
            foundation,
        )
        web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        self.assertIn(
            'ReleaseCompliancePanel(controller: _compliance!)',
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
        self.assertIn('redaction', lowered)
        self.assertIn('redline', lowered)
        self.assertIn('v-022', lowered)
        self.assertIn('commercial', lowered)


if __name__ == '__main__':
    unittest.main()
