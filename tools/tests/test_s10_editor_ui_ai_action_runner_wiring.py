"""4.73 editor AI workbench action execution wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-editor-ui-ai-action-runner-wiring-v1'
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = 'c2da320ed27c35433f48f055e372a35a5a70f2bd'
CARD = 'https://huggingface.co/stabilityai/stable-audio-open-small'
IO_IMPORT = re.compile(r'''import\s+['"]dart:io['"]''')
SAFE = (
    ROOT / 'packages/studio_editor_ui/lib/ai_workbench_actions.dart',
    ROOT / 'packages/studio_editor_ui/lib/model_pack_manager.dart',
    ROOT / 'packages/studio_model_install/lib/studio_model_install_catalog.dart',
    ROOT / 'packages/studio_model_install/lib/src/gated_types.dart',
)
UNTOUCHED_SAMPLE = (
    'V-017', 'V-018', 'V-025', 'I-028', 'I-036', 'I-037', 'I-033',
)
FROZEN_CHANNEL_TEST = ROOT / 'tools/tests/test_s10_hf_gated_download_channel.py'


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class EditorUiAiActionRunnerWiringTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-editor-ui-ai-action-runner-wiring-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0356-s10-editor-ui-ai-action-runner-wiring.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.actions = (
            ROOT / 'packages/studio_editor_ui/lib/ai_workbench_actions.dart'
        ).read_text()
        cls.demo_runner = (
            ROOT / 'apps/studio_demo/lib/linux_ai_action_runner.dart'
        ).read_text()
        cls.demo_main = (ROOT / 'apps/studio_demo/lib/main.dart').read_text()
        cls.web_main = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        cls.channel = (
            ROOT / 'packages/studio_model_install/lib/src/gated_download.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.73')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0356')
        self.assertFalse(self.contract['pinnedDigestsReady'])
        self.assertFalse(self.contract['dartIoImportedByActionLibrary'])
        self.assertFalse(self.contract['webImportsDesktopRunner'])
        self.assertFalse(self.contract['grantMinted'])
        self.assertFalse(self.contract['v017Passed'])
        self.assertTrue(self.contract['v017RemainsBlocked'])
        self.assertEqual(self.contract['v017RemainingAcceptance'], V017_RA)
        self.assertEqual(
            self.contract['localRuntimeUnavailableCode'],
            'LOCAL_RUNTIME_UNAVAILABLE',
        )
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        v017 = next(t for t in self.status['tasks'] if t['id'] == 'V-017')
        self.assertEqual(v017['status'], 'blocked')
        self.assertEqual(v017['remainingAcceptance'], V017_RA)
        i033 = next(t for t in self.status['tasks'] if t['id'] == 'I-033')
        self.assertIn(I033_FUND, json.dumps(i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(i033, ensure_ascii=False))

    def test_untouched_task_fields_keep_4_72_text(self):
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
        for task_id in UNTOUCHED_SAMPLE:
            for field in fields:
                self.assertEqual(
                    after_by[task_id].get(field),
                    before_by[task_id].get(field),
                    f'{task_id}.{field} changed',
                )
        # Prefix-only: asOf / nextPriority may change; task bodies must not.
        self.assertEqual(before['counts'], self.status['counts'])
        before_tasks = {item['id']: item for item in before['tasks']}
        for task_id, item in after_by.items():
            for field in fields:
                self.assertEqual(
                    item.get(field),
                    before_tasks[task_id].get(field),
                    f'{task_id}.{field} changed',
                )

    def test_web_safe_sources_desktop_binding_and_docs(self):
        for path in SAFE:
            self.assertIsNone(
                IO_IMPORT.search(path.read_text()),
                f'{path} imports dart:io',
            )
        for text in (self.plan, self.adr, self.reviews, self.actions):
            self.assertIn('EditorAiActionController', text)
            self.assertIn('EditorAiActionRunner', text)
            self.assertIn('AiWorkbenchActionPanel', text)
            self.assertIn('LOCAL_RUNTIME_UNAVAILABLE', text)
            self.assertIn(V017_RA, text)
        self.assertIn(CARD, self.channel)
        self.assertIn('pinnedDigestsReady = false', self.channel)
        frozen = FROZEN_CHANNEL_TEST.read_text()
        self.assertIn(CARD, frozen)
        self.assertIn('LinuxEditorAiActionRunner', self.demo_runner)
        self.assertIn('WhisperCppLinuxRuntime', self.demo_runner)
        self.assertIn('HtdemucsLinuxRuntime', self.demo_runner)
        self.assertIn('LinuxEditorAiActionRunner', self.demo_main)
        self.assertIn('LocalRuntimeUnavailableRunner', self.web_main)
        self.assertNotIn('linux_ai_action_runner.dart', self.web_main)
        self.assertNotIn('studio_audio_tools', self.web_main)
        self.assertIsNone(IO_IMPORT.search(self.web_main))
        self.assertIn('import \'dart:io\'', self.demo_runner)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        self.assertFalse(
            'tools/tests/test_s10_hf_gated_download_channel.py'
            in subprocess.check_output(
                ['git', 'diff', '--name-only', BASE],
                cwd=ROOT,
                text=True,
            )
        )


if __name__ == '__main__':
    unittest.main()
