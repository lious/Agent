"""3.82 I-055 DEV locale and accessibility checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s12d-i055-locale-accessibility-v1'
I025 = ROOT / 'packages/studio_editor_ui/test/workbench/visual_language/i025_workbench_visual_language_test.dart'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class I055LocaleAccessibilityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s12d-i055-locale-accessibility-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0280-s12d-i055-locale-accessibility.md').read_text()
        cls.src = (ROOT / 'packages/studio_editor_ui/lib/l10n/accessibility_actions.dart').read_text()
        cls.i025 = I025.read_text()
        cls.visual = (ROOT / 'packages/studio_editor_ui/lib/workbench_visual_language.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.i055 = next(item for item in cls.status['tasks'] if item['id'] == 'I-055')
        cls.i035 = next(item for item in cls.status['tasks'] if item['id'] == 'I-035')
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')

    def test_increment_lands_dev_bindings_without_completing_i055(self):
        self.assertEqual(self.contract['increment'], '3.82')
        self.assertEqual(self.contract['base'], 'a677fdfb99393d10efe9795dab1e4de6e16078ab')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertEqual(self.i055['status'], 'planned')
        self.assertFalse(self.i055['fullTaskComplete'])
        self.assertIn('Increment 3.82', self.i055['implementedScope'] + self.i055['remainingScope'])
        self.assertEqual(self.i035['status'], 'planned')
        self.assertIn('class LocaleBundle', self.src)
        self.assertIn('class AccessibilityActionMap', self.src)
        self.assertIn('class TimelineListAlternative', self.src)
        self.assertIn('class KeyboardFocusSession', self.src)
        self.assertIn('DRAG_ONLY_ACTION', self.src)
        self.assertIn('AUTO_TRANSLATE_FORBIDDEN', self.src)
        self.assertIn('I-055 stays planned', self.plan_flat)
        self.assertFalse(self.contract['realDeviceScreenReaderClaimed'])
        self.assertFalse(self.contract['artPageWidgetApiInvented'])
        self.assertFalse(self.contract['frozenI025SuiteRewritten'])
        self.assertIn('not I-055', self.visual)
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertFalse(self.contract['v020Passed'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To381'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        for task_id in ('I-030', 'I-037', 'I-042', 'I-043', 'I-044', 'I-045', 'I-047', 'I-048', 'I-049', 'I-050'):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertEqual(item['status'], 'partial', task_id)
            self.assertFalse(item['fullTaskComplete'], task_id)

    def test_frozen_files_and_prior_contracts_stay(self):
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
