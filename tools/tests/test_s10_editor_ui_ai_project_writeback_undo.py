"""4.75 AI project writeback / undo wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-editor-ui-ai-project-writeback-undo-v1'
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
BASE = 'e5f4fa76b7f5c533033b7653ef7be254cec9d0cc'
CARD = 'https://huggingface.co/stabilityai/stable-audio-open-small'
IO_IMPORT = re.compile(r'''import\s+['"]dart:io['"]''')
SAFE = (
    ROOT / 'packages/studio_editor_ui/lib/ai_project_writeback.dart',
    ROOT / 'packages/studio_editor_ui/lib/ai_workbench_actions.dart',
    ROOT / 'packages/studio_editor_ui/lib/model_pack_manager.dart',
    ROOT / 'apps/studio_web/lib/browser_command_port.dart',
)
FROZEN = (
    'tools/tests/test_s10_hf_gated_download_channel.py',
    'tools/tests/test_s10_editor_ui_model_catalog_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_action_runner_wiring.py',
    'tools/tests/test_s10_editor_desktop_full_runtime_gated_wiring.py',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class EditorUiAiProjectWritebackUndoTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-editor-ui-ai-project-writeback-undo-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0358-s10-editor-ui-ai-project-writeback-undo.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.writeback = (
            ROOT / 'packages/studio_editor_ui/lib/ai_project_writeback.dart'
        ).read_text()
        cls.panel = (
            ROOT / 'packages/studio_editor_ui/lib/ai_workbench_actions.dart'
        ).read_text()
        cls.foundation = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        cls.web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.75')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0358')
        self.assertFalse(self.contract['dartIoImportedByWritebackLibrary'])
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

    def test_untouched_task_fields_keep_4_74_text(self):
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
        for text in (self.plan, self.adr, self.reviews, self.writeback):
            self.assertIn('EditorAiWritebackController', text)
            self.assertIn('ProjectCommandPort', text)
            self.assertIn(V017_RA, text)
            self.assertIn(V025_RA, text)
        self.assertIn(CARD, self.adr)
        self.assertIn(CARD, self.plan)
        self.assertIn(CARD, self.reviews)
        self.assertIn('SetCaptions', self.writeback)
        self.assertIn('SetMarkers', self.writeback)
        self.assertIn('automatic: true', self.writeback)
        self.assertIn('ai-writeback-apply', self.panel)
        self.assertIn('ai-writeback-undo', self.panel)
        self.assertIn('ai-writeback-redo', self.panel)
        self.assertIn('WorkspaceProjectCommandPort', self.foundation)
        self.assertIn('BrowserProjectCommandPort', self.web)
        self.assertNotIn('linux_ai_action_runner.dart', self.web)
        self.assertNotIn('linux_gated_download_bridge.dart', self.web)
        self.assertIsNone(IO_IMPORT.search(self.web))
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        changed = subprocess.check_output(
            ['git', 'diff', '--name-only', BASE],
            cwd=ROOT,
            text=True,
        )
        for path in FROZEN:
            self.assertNotIn(path, changed)


if __name__ == '__main__':
    unittest.main()
