"""4.77 Web / Linux build walkthrough checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-web-linux-build-walkthrough-v1'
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
BASE = '562a1060c2c223220a1cc2d4d6c6f2de82412b65'
CARD = 'https://huggingface.co/stabilityai/stable-audio-open-small'
IO_IMPORT = re.compile(r'''import\s+['"]dart:io['"]''')
FROZEN = (
    'tools/tests/test_s10_hf_gated_download_channel.py',
    'tools/tests/test_s10_editor_ui_model_catalog_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_action_runner_wiring.py',
    'tools/tests/test_s10_editor_desktop_full_runtime_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_project_writeback_undo.py',
    'tools/tests/test_s10_editor_ui_model_pack_transfer_progress_uninstall.py',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class WebLinuxBuildWalkthroughTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.report = json.loads((EV / 'build-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-web-linux-build-walkthrough-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0360-s10-web-linux-build-walkthrough.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.pending = (
            ROOT / 'apps/studio_web/lib/pending_result_idb.dart'
        ).read_text()
        cls.web_main = (ROOT / 'apps/studio_web/lib/main.dart').read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.77')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0360')
        self.assertFalse(self.contract['dartIoImportedByStudioWeb'])
        self.assertEqual(self.contract['analyzerIssuesAfterCleanup'], 0)
        self.assertFalse(self.contract['buildArtifactsCommitted'])
        self.assertFalse(self.contract['v017Passed'])
        self.assertFalse(self.contract['v025Passed'])
        self.assertTrue(self.contract['v017RemainsBlocked'])
        self.assertTrue(self.contract['v025RemainsPlanned'])
        self.assertEqual(self.contract['v017RemainingAcceptance'], V017_RA)
        self.assertEqual(self.contract['v025RemainingAcceptance'], V025_RA)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        v017 = next(t for t in self.status['tasks'] if t['id'] == 'V-017')
        v025 = next(t for t in self.status['tasks'] if t['id'] == 'V-025')
        self.assertEqual(v017['status'], 'blocked')
        self.assertEqual(v017['remainingAcceptance'], V017_RA)
        self.assertEqual(v025['status'], 'planned')
        self.assertEqual(v025['remainingAcceptance'], V025_RA)

    def test_untouched_task_fields_keep_4_76_text(self):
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

    def test_web_safe_cleanup_and_docs(self):
        self.assertIn('isA<JSString>()', self.pending)
        self.assertNotIn('is! JSString', self.pending)
        self.assertIn('PENDING_RESULT_INTEGRITY', self.pending)
        self.assertIsNone(IO_IMPORT.search(self.pending))
        self.assertIsNone(IO_IMPORT.search(self.web_main))
        web_libs = ROOT / 'apps/studio_web/lib'
        for path in web_libs.rglob('*.dart'):
            self.assertIsNone(
                IO_IMPORT.search(path.read_text()),
                f'{path} imports dart:io',
            )
        for text in (self.plan, self.adr, self.reviews):
            self.assertIn(V017_RA, text)
            self.assertIn(V025_RA, text)
            self.assertIn(CARD, text)
            self.assertIn('flutter build web', text)
            self.assertIn('flutter build linux --debug', text)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        license_core = (
            ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        )
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)

    def test_build_report_is_honest_and_uncommitted(self):
        self.assertEqual(self.report['timezone'], 'Asia/Shanghai')
        self.assertEqual(self.report['analyzer']['exitCode'], 0)
        self.assertEqual(self.report['analyzer']['summary'], 'No issues found!')
        web = self.report['webBuild']
        linux = self.report['linuxBuild']
        self.assertEqual(web['command'], 'flutter build web')
        self.assertEqual(web['workingDirectory'], 'apps/studio_web')
        self.assertEqual(web['exitCode'], 0)
        self.assertGreater(web['durationSeconds'], 0)
        self.assertFalse(web['committed'])
        artifacts = web['artifactsBytes']
        self.assertGreater(artifacts['main.dart.js'], 1_000_000)
        self.assertGreater(artifacts['index.html'], 0)
        self.assertGreater(artifacts['flutter_bootstrap.js'], 0)
        self.assertEqual(linux['command'], 'flutter build linux --debug')
        self.assertEqual(linux['workingDirectory'], 'apps/studio_demo')
        self.assertEqual(linux['exitCode'], 0)
        self.assertGreater(linux['durationSeconds'], 0)
        self.assertFalse(linux['committed'])
        self.assertEqual(
            linux['executablePath'],
            'apps/studio_demo/build/linux/x64/debug/bundle/studio_demo',
        )
        self.assertGreater(linux['executableBytes'], 0)
        self.assertGreater(linux['flutterEngineLibraryBytes'], 1_000_000)
        self.assertEqual(self.report['webTests']['exitCode'], 0)
        self.assertEqual(self.report['webChromeTests']['exitCode'], 0)
        tracked = subprocess.check_output(
            ['git', 'ls-files', 'apps/studio_web/build', 'apps/studio_demo/build'],
            cwd=ROOT,
            text=True,
        ).strip()
        self.assertEqual(tracked, '')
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
