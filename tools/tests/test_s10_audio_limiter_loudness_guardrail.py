"""4.83 audio limiter / loudness DSP wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-audio-limiter-loudness-dsp-v1'
PKG = ROOT / 'packages/studio_audio_dsp'
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
V025_RA = (
    '已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；'
    '同hash同参数付费解析≤1；删除后命中=0。'
)
V024_RA = (
    '目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；'
    '无NaN；同fixture输出误差在冻结容差内。'
)
I060_RA = (
    'truepeak/长度达到V-024；同图预览/导出算法一致；'
    'preset改变可undo；手调音量不被分析改写。'
)
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = 'aa572566c9266ee83a4dba37138ca6015d9b0632'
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
    'tools/tests/test_s10_release_compliance_guardrail.py',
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
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def task(status, task_id):
    return next(item for item in status['tasks'] if item['id'] == task_id)


class AudioLimiterLoudnessGuardrailTests(unittest.TestCase):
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
            ROOT / 'docs/studio/spec/s10-audio-limiter-loudness-dsp-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0366-s10-audio-limiter-loudness-dsp.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.barrel = (PKG / 'lib/studio_audio_dsp.dart').read_text()
        cls.store = (ROOT / 'packages/studio_store/lib/studio_store.dart').read_text()
        cls.panel = (
            ROOT / 'packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.83')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0366')
        self.assertFalse(self.contract['dartIoImportedByWebSafeBarrel'])
        self.assertFalse(self.contract['v024Claimed'])
        self.assertFalse(self.contract['i060Claimed'])
        self.assertFalse(self.contract['advancedDspQualified'])
        self.assertFalse(self.contract['defaultExportUsesLimiter'])
        self.assertTrue(self.contract['previewUsesExportAlgorithm'])
        self.assertEqual(self.contract['truePeakCeilingDbTpDefault'], -1.0)
        self.assertEqual(self.contract['truePeakToleranceDb'], 0.1)
        self.assertEqual(self.contract['lengthErrorSamplesMax'], 1)
        self.assertEqual(self.contract['sqliteUserVersion'], 9)
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        self.assertEqual(task(self.status, 'V-024')['status'], 'planned')
        self.assertEqual(task(self.status, 'I-060')['status'], 'planned')
        base_status = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        for tid in ('V-024', 'I-060', 'V-022', 'I-053', 'I-009', 'I-023', 'V-017', 'V-025'):
            self.assertEqual(
                task(self.status, tid)['remainingAcceptance'],
                task(base_status, tid)['remainingAcceptance'],
                tid,
            )
        self.assertEqual(task(self.status, 'V-024')['remainingAcceptance'], V024_RA)
        self.assertEqual(task(self.status, 'I-060')['remainingAcceptance'], I060_RA)

    def test_official_acceptance_and_license_untouched(self):
        blob = json.dumps(self.status, ensure_ascii=False)
        self.assertIn(V017_RA, blob)
        self.assertIn(V025_RA, blob)
        self.assertIn(V024_RA, blob)
        self.assertIn(I060_RA, blob)
        self.assertIn(V017_RA, self.adr)
        self.assertIn(V025_RA, self.adr)
        self.assertIn(V024_RA, self.adr)
        self.assertIn(I060_RA, self.adr)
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
        self.assertIn('AudioLoudnessLimiterPanel', self.panel)
        self.assertIn(
            'code-layer DSP / V-024 and I-060 remain planned',
            self.panel,
        )
        self.assertIn('does not claim', self.barrel)
        self.assertIn('V-024 or I-060', self.barrel)
        limiter = (PKG / 'lib/src/limiter.dart').read_text()
        self.assertIn('v024Claimed', limiter)
        self.assertIn('defaultExportUsesLimiter', limiter)
        self.assertIn('ITU-R BS.1770-4', self.plan)
        foundation = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        self.assertIn(
            'AudioLoudnessLimiterPanel(controller: _loudness)',
            foundation,
        )
        web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        self.assertIn(
            'AudioLoudnessLimiterPanel(controller: _loudness!)',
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
        self.assertIn('true-peak', lowered)
        self.assertIn('redline', lowered)
        self.assertIn('v-024', lowered)
        self.assertIn('i-060', lowered)


if __name__ == '__main__':
    unittest.main()
