"""4.84 i18n / RTL / accessibility wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-i055-i18n-rtl-a11y-wiring-v1'
PKG = ROOT / 'packages/studio_i18n_a11y'
I055_RA = (
    '中英/RTL测试无截断关键动作；无拖拽也能split/trim/save/export；'
    '200%字号与键盘焦点顺序可用。 Increment 3.82 已在 packages/studio_editor_ui '
    '的 LocaleBundle / AccessibilityActionMap / AccessibilityAuditor '
    '层官方化上述协议（中英与 RTL 夹具关键动作不截断、split/trim/save/export '
    '不必拖拽、200% 字号确认/取消仍可点、键盘焦点顺序可用），但真机读屏与用户'
    '可用性仍须人工测试，不宣传未验收语言质量，不据此把 I-055 标 complete。 '
    'Increment 4.30 已在 SemanticTree 层补齐 12D 片段/图层替代操作组件接口'
    '（不必双指拖即可 select/jump/in-out/nudge/lock 与图层上下移/数值变换/修边），'
    '但真机读屏、用户可用性与市场化语言质量仍未验收，不宣称 OS 辅助设备通过，'
    '不据此把 I-055 标 complete。'
)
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
BASE = '073eca98e5cf4333c72b1cc091d7b1258023a1f7'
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
    'tools/tests/test_s10_audio_limiter_loudness_guardrail.py',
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
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def task(status, task_id):
    return next(item for item in status['tasks'] if item['id'] == task_id)


class I055I18nRtlA11yGuardrailTests(unittest.TestCase):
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
            ROOT / 'docs/studio/spec/s10-i055-i18n-rtl-a11y-wiring-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0367-s10-i055-i18n-rtl-a11y-wiring.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.barrel = (PKG / 'lib/studio_i18n_a11y.dart').read_text()
        cls.store = (ROOT / 'packages/studio_store/lib/studio_store.dart').read_text()
        cls.panel = (
            ROOT / 'packages/studio_editor_ui/lib/locale_accessibility_panel.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.84')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0367')
        self.assertFalse(self.contract['dartIoImportedByWebSafeBarrel'])
        self.assertFalse(self.contract['i055Claimed'])
        self.assertFalse(self.contract['marketedLanguageQualityClaimed'])
        self.assertFalse(self.contract['realScreenReaderQualified'])
        self.assertTrue(self.contract['explicitEnglishFallback'])
        self.assertTrue(self.contract['timelineTimeAxisAlwaysLtr'])
        self.assertTrue(self.contract['frozenLocaleBundleUntouched'])
        self.assertTrue(self.contract['frozenSemanticTreeUntouched'])
        self.assertEqual(
            self.contract['locales'],
            ['en', 'zh-Hans', 'ja', 'es', 'ar'],
        )
        self.assertEqual(self.contract['catalogKeyCount'], 36)
        self.assertEqual(self.contract['sqliteUserVersion'], 9)
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        self.assertEqual(task(self.status, 'I-055')['status'], 'planned')
        base_status = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        for tid in (
            'I-055',
            'V-024',
            'I-060',
            'V-022',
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
        self.assertEqual(task(self.status, 'I-055')['remainingAcceptance'], I055_RA)
        self.assertEqual(task(self.status, 'V-024')['remainingAcceptance'], V024_RA)
        self.assertEqual(task(self.status, 'I-060')['remainingAcceptance'], I060_RA)

    def test_official_acceptance_and_license_untouched(self):
        blob = json.dumps(self.status, ensure_ascii=False)
        self.assertIn(I055_RA, blob)
        self.assertIn(V017_RA, blob)
        self.assertIn(V025_RA, blob)
        self.assertIn(V024_RA, blob)
        self.assertIn(I060_RA, blob)
        self.assertIn(I055_RA, self.adr)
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
        self.assertNotIn('startI055', self.panel)
        self.assertNotIn('startI055', self.barrel)
        self.assertIn('LocaleAccessibilityPanel', self.panel)
        self.assertIn("badge.honesty", self.panel)
        catalog_src = (PKG / 'lib/src/catalog.dart').read_text()
        self.assertIn(
            'code-layer i18n/a11y / I-055 remains planned',
            catalog_src,
        )
        self.assertIn('does not claim', self.barrel)
        self.assertIn('I-055', self.barrel)
        coordinator = (PKG / 'lib/src/coordinator.dart').read_text()
        self.assertIn('i055Claimed', coordinator)
        self.assertIn('marketedLanguageQualityClaimed', coordinator)
        self.assertIn('realScreenReaderQualified', coordinator)
        direction = (PKG / 'lib/src/locale.dart').read_text()
        self.assertIn('playbackProgressesForward', direction)
        self.assertIn('forceRtlPreview', direction)
        self.assertIn('timelineTimeAxis', direction)
        catalog = (PKG / 'lib/src/catalog.dart').read_text()
        self.assertIn('messageKeyMissing', catalog)
        self.assertIn('rawKeyLeakage', catalog)
        self.assertIn('hasKeyParity', catalog)
        codes = (PKG / 'lib/src/codes.dart').read_text()
        self.assertIn('MESSAGE_KEY_MISSING', codes)
        self.assertIn('RAW_KEY_LEAKAGE', codes)
        self.assertIn('MessageCatalog', self.plan)
        foundation = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        self.assertIn(
            'LocaleAccessibilityPanel(controller: _localeA11y)',
            foundation,
        )
        self.assertIn('themeOr(', foundation)
        web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        self.assertIn(
            'LocaleAccessibilityPanel(controller: _localeA11y!)',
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
        self.assertIn('rtl', lowered)
        self.assertIn('redline', lowered)
        self.assertIn('i-055', lowered)
        self.assertIn('localebundle', lowered)


if __name__ == '__main__':
    unittest.main()
