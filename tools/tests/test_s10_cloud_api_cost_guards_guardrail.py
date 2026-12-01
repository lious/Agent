"""4.81 cloud API adapters / cost-guard wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-cloud-api-adapters-cost-guards-v1'
PKG = ROOT / 'packages/studio_cloud_ports'
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
V025_RA = (
    '已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；'
    '同hash同参数付费解析≤1；删除后命中=0。'
)
V019_RA = (
    '请求能力字段100%对应官方版本；不支持模式提交数=0；'
    '6样本≥4个审片≥3.5/5为初始质量目标；unknown提交重POST=0。'
)
V021_RA = (
    '同idempotency key最多1次外部提交；100重复回调1次入账；'
    'lease过期仅1 writer；冷启/失败/存储/出口/审核成本项无遗漏。'
)
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '2b07211c5404d94e1e18a7f8e4604669fb839e8f'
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
    'packages/studio_billing/lib/entitlement_ledger.dart',
    'packages/studio_billing/test/billing/entitlements/i053_entitlement_ledger_test.dart',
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


class CloudApiCostGuardsGuardrailTests(unittest.TestCase):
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
            ROOT / 'docs/studio/spec/s10-cloud-api-adapters-cost-guards-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0364-s10-cloud-api-adapters-cost-guards.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.barrel = (PKG / 'lib/studio_cloud_ports.dart').read_text()
        cls.store = (ROOT / 'packages/studio_store/lib/studio_store.dart').read_text()
        cls.panel = (
            ROOT / 'packages/studio_editor_ui/lib/cloud_jobs_quota_panel.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.81')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0364')
        self.assertFalse(self.contract['dartIoImportedByWebSafeBarrel'])
        self.assertFalse(self.contract['v019Claimed'])
        self.assertFalse(self.contract['v021Claimed'])
        self.assertFalse(self.contract['paidApiCalled'])
        self.assertFalse(self.contract['liveProviderConnected'])
        self.assertEqual(self.contract['liveNetworkCalls'], 0)
        self.assertEqual(self.contract['paidApiSpendUsd'], 0)
        self.assertTrue(self.contract['requestCloudAsrStillToolNotAllowed'])
        self.assertTrue(self.contract['localPackMissingSilentPromotionForbidden'])
        self.assertEqual(self.contract['sqliteUserVersion'], 9)
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        self.assertEqual(task(self.status, 'V-019')['status'], 'blocked')
        self.assertEqual(task(self.status, 'V-021')['status'], 'blocked')
        self.assertEqual(task(self.status, 'I-053')['status'], 'partial')
        self.assertEqual(task(self.status, 'V-022')['status'], 'blocked')
        base_status = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        for tid in ('V-019', 'V-021', 'I-053', 'V-022', 'V-017', 'V-025'):
            self.assertEqual(
                task(self.status, tid)['remainingAcceptance'],
                task(base_status, tid)['remainingAcceptance'],
                tid,
            )
        self.assertEqual(task(self.status, 'V-019')['remainingAcceptance'], V019_RA)
        self.assertEqual(task(self.status, 'V-021')['remainingAcceptance'], V021_RA)

    def test_official_acceptance_and_license_untouched(self):
        blob = json.dumps(self.status, ensure_ascii=False)
        self.assertIn(V017_RA, blob)
        self.assertIn(V025_RA, blob)
        self.assertIn(V019_RA, blob)
        self.assertIn(V021_RA, blob)
        self.assertIn(V017_RA, self.adr)
        self.assertIn(V025_RA, self.adr)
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
        self.assertIn('CloudJobsQuotaPanel', self.panel)
        self.assertIn('simulated / live cloud provider disabled', self.panel)
        self.assertIn('LOCAL_PACK_MISSING_NO_CLOUD_PROMOTION', self.plan)
        codes = (PKG / 'lib/src/codes.dart').read_text()
        for name in (
            'LOCAL_PACK_MISSING_NO_CLOUD_PROMOTION',
            'CLOUD_COST_SPIKE_BLOCKED',
            'CLOUD_BUDGET_CAP_EXCEEDED',
            'CLOUD_QUOTE_EXPIRED',
            'CLOUD_LIVE_PROVIDER_DISABLED',
        ):
            self.assertIn(name, codes)
        self.assertIn('does not claim', self.barrel)
        self.assertIn('V-019 or V-021', self.barrel)
        outbox = (PKG / 'lib/src/outbox.dart').read_text()
        self.assertIn('v019Claimed', outbox)
        self.assertIn('v021Claimed', outbox)
        self.assertIn('idempotencyKey', outbox)
        asr_job = (
            ROOT / 'packages/studio_audio_tools/lib/asr/transcription_job.dart'
        ).read_text()
        self.assertIn("TOOL_NOT_ALLOWED", asr_job)
        self.assertIn('requestCloudAsr', asr_job)
        inbox = (ROOT / 'packages/studio_gateway/lib/callback_inbox.dart').read_text()
        self.assertIn('v021Claimed', inbox)
        foundation = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        self.assertIn('CloudJobsQuotaPanel(controller: _cloud)', foundation)
        web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        self.assertIn('CloudJobsQuotaPanel(controller: _cloud!)', web)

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
        self.assertIn('idempotency', lowered)
        self.assertIn('redline', lowered)
        self.assertIn('v-019', lowered)
        self.assertIn('v-021', lowered)


if __name__ == '__main__':
    unittest.main()
