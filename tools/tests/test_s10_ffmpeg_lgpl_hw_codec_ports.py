"""4.78 FFmpeg LGPL hardware codec port wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-ffmpeg-lgpl-hw-codec-ports-v1'
PKG = ROOT / 'packages/studio_hw_codec_ports'
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
V025_RA = (
    '已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；'
    '同hash同参数付费解析≤1；删除后命中=0。'
)
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '9ad66182d7d523496b8a825397eecad33d737dee'
CARD = 'https://huggingface.co/stabilityai/stable-audio-open-small'
GPL = 'HW_CODEC_GPL_FORBIDDEN'
IO_IMPORT = re.compile(r'''import\s+['"]dart:io['"]''')
SAFE = (
    PKG / 'lib/studio_hw_codec_ports.dart',
    PKG / 'lib/src/policy.dart',
    PKG / 'lib/src/codes.dart',
    PKG / 'lib/src/ledger.dart',
    PKG / 'lib/src/port.dart',
    PKG / 'lib/src/apple_bridge.dart',
    PKG / 'lib/src/android_bridge.dart',
    PKG / 'lib/src/windows_bridge.dart',
    PKG / 'lib/src/linux_bridge.dart',
)
FROZEN = (
    'tools/tests/test_s10_hf_gated_download_channel.py',
    'tools/tests/test_s10_editor_ui_model_catalog_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_action_runner_wiring.py',
    'tools/tests/test_s10_editor_desktop_full_runtime_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_project_writeback_undo.py',
    'tools/tests/test_s10_editor_ui_model_pack_transfer_progress_uninstall.py',
    'tools/tests/test_s10_web_linux_build_walkthrough.py',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class FfmpegLgplHwCodecPortsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.probe = json.loads((EV / 'linux-ffmpeg-probe.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-ffmpeg-lgpl-hw-codec-ports-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0361-s10-ffmpeg-lgpl-hw-codec-ports.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.barrel = (PKG / 'lib/studio_hw_codec_ports.dart').read_text()
        cls.io_barrel = (PKG / 'lib/studio_hw_codec_ports_io.dart').read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.78')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0361')
        self.assertFalse(self.contract['dartIoImportedByWebSafeBarrel'])
        self.assertFalse(self.contract['hardwarePortsMarkedCompleteOrPartial'])
        for key in ('i016Status', 'i017Status', 'i018Status', 'i019Status'):
            self.assertEqual(self.contract[key], 'planned')
        self.assertFalse(self.contract['v017Passed'])
        self.assertFalse(self.contract['v025Passed'])
        self.assertTrue(self.contract['v017RemainsBlocked'])
        self.assertTrue(self.contract['v025RemainsPlanned'])
        self.assertEqual(self.contract['canonicalGplCode'], GPL)
        self.assertEqual(self.contract['v017RemainingAcceptance'], V017_RA)
        self.assertEqual(self.contract['v025RemainingAcceptance'], V025_RA)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        for task_id in ('I-016', 'I-017', 'I-018', 'I-019'):
            item = next(t for t in self.status['tasks'] if t['id'] == task_id)
            self.assertEqual(item['status'], 'planned', task_id)
        v017 = next(t for t in self.status['tasks'] if t['id'] == 'V-017')
        v025 = next(t for t in self.status['tasks'] if t['id'] == 'V-025')
        self.assertEqual(v017['status'], 'blocked')
        self.assertEqual(v017['remainingAcceptance'], V017_RA)
        self.assertEqual(v025['status'], 'planned')
        self.assertEqual(v025['remainingAcceptance'], V025_RA)

    def test_untouched_task_fields_keep_4_77_text(self):
        before = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
                text=True,
            )
        )
        before_by = {item['id']: item for item in before['tasks']}
        after_by = {item['id']: item for item in self.status['tasks']}
        fields = (
            'remainingAcceptance', 'remainingScope', 'implementedScope',
            'status', 'evidence', 'blockers',
        )
        self.assertEqual(before['counts'], self.status['counts'])
        for task_id, item in after_by.items():
            for field in fields:
                self.assertEqual(
                    item.get(field),
                    before_by[task_id].get(field),
                    f'{task_id}.{field} changed',
                )

    def test_web_safe_sources_and_docs(self):
        for path in SAFE:
            self.assertIsNone(
                IO_IMPORT.search(path.read_text()),
                f'{path} imports dart:io',
            )
        self.assertIsNone(IO_IMPORT.search(self.barrel))
        self.assertIn('export \'src/linux_host_probe.dart\'', self.io_barrel)
        io_src = (PKG / 'lib/src/linux_host_probe.dart').read_text()
        self.assertIsNotNone(IO_IMPORT.search(io_src))
        for text in (self.plan, self.adr, self.reviews, self.barrel):
            self.assertIn(V017_RA, text)
            self.assertIn(V025_RA, text)
        self.assertIn(CARD, self.adr)
        self.assertIn(CARD, self.plan)
        self.assertIn(CARD, self.reviews)
        self.assertIn('FfmpegLgplPolicy', self.plan)
        self.assertIn('LinuxFfmpegHostProbe', self.plan)
        self.assertIn('AppleVideoToolboxBridge', self.adr)
        self.assertIn('AndroidMediaCodecBridge', self.adr)
        self.assertIn('WindowsD3d11MfBridge', self.adr)
        self.assertIn('LinuxVaapiPipeWireBridge', self.adr)
        self.assertIn(GPL, self.plan)
        self.assertIn('BACKGROUND_CHECKPOINT_SAVED', self.adr)
        self.assertIn('D3D11_DEVICE_RESET_STALE_TEXTURE', self.adr)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        license_core = (
            ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        )
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)

    def test_live_linux_probe_is_honest(self):
        self.assertTrue(self.probe['gplEnabled'])
        self.assertIn('--enable-gpl', self.probe['gplFlagsFound'])
        self.assertFalse(self.probe['commercialDistributionAllowed'])
        self.assertEqual(self.probe['refusalCode'], GPL)
        self.assertFalse(self.probe['renderNodePresent'])
        self.assertEqual(self.probe['renderNodes'], [])
        self.assertFalse(self.probe['vaapiUsableOnThisHost'])
        self.assertTrue(self.probe['vaapiListedInHwaccels'])
        self.assertTrue(self.probe['vaapiEncoderPresent'])
        notes = ' '.join(self.probe['notes'])
        self.assertIn('GPL-configured', notes)
        self.assertIn('render node', notes)
        changed = subprocess.check_output(
            ['git', 'diff', '--name-only', BASE],
            cwd=ROOT,
            text=True,
        )
        self.assertNotIn('apps/studio_web/build/', changed)
        self.assertNotIn('apps/studio_demo/build/', changed)
        for path in FROZEN:
            self.assertNotIn(path, changed)


if __name__ == '__main__':
    unittest.main()
