"""4.30 workbench product chrome and 12D semantic-tree checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s1-workbench-product-chrome-v1'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class WorkbenchChromeAndSemanticTreeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.chrome_plan = (ROOT / 'docs/studio/spec/s1-workbench-product-chrome-v1.md').read_text()
        cls.tree_plan = (ROOT / 'docs/studio/spec/s12d-clip-layer-semantic-tree-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0314-workbench-chrome-and-semantic-tree.md').read_text()
        cls.chrome_src = (ROOT / 'packages/studio_editor_ui/lib/workbench_product_chrome.dart').read_text()
        cls.tree_src = (ROOT / 'packages/studio_editor_ui/lib/l10n/semantic_tree.dart').read_text()
        cls.actions_src = (ROOT / 'packages/studio_editor_ui/lib/l10n/accessibility_actions.dart').read_text()
        cls.by = {item['id']: item for item in cls.status['tasks']}
        cls.plan_flat = ' '.join((cls.chrome_plan + cls.tree_plan + cls.adr).replace('`', '').split())

    def test_increment_lands_component_interfaces_without_rewriting_foundation_or_completing_gates(self):
        self.assertEqual(self.contract['increment'], '4.30')
        self.assertEqual(self.contract['base'], '5318d2dd1cffd2d350aee87bb02d639686e62a55')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['officialAmendmentNotSilentRewrite'])
        self.assertEqual(self.by['I-025']['status'], 'partial')
        self.assertFalse(self.by['I-025']['fullTaskComplete'])
        self.assertEqual(
            self.by['I-025']['remainingAcceptance'],
            '恢复最后durable编辑；导出通过I-024。',
        )
        self.assertIn('Increment 4.30', self.by['I-025']['implementedScope'])
        self.assertIn('Increment 4.30', self.by['I-025']['remainingScope'])
        self.assertEqual(self.by['I-055']['status'], 'planned')
        self.assertFalse(self.by['I-055']['fullTaskComplete'])
        self.assertIn('Increment 4.30', self.by['I-055']['implementedScope'])
        self.assertIn('不据此把 I-055 标 complete', self.by['I-055']['remainingAcceptance'])
        self.assertEqual(self.by['I-061']['status'], 'planned')
        self.assertFalse(self.by['I-061']['fullTaskComplete'])
        self.assertFalse(self.by['V-026']['fullTaskComplete'])
        self.assertIn('class WorkbenchProductChrome', self.chrome_src)
        self.assertIn('officialShotListFields', self.chrome_src)
        self.assertIn('AGENT_IMPLICIT_AUTHORITY', self.chrome_src)
        self.assertIn('UNCONFIRMED_PAID_START', self.chrome_src)
        self.assertIn('COMMAND_WORKBENCH_ZONE_FORBIDDEN', self.chrome_src)
        self.assertIn('class SemanticTree', self.tree_src)
        self.assertIn('MISSING_CLIP_ALTERNATIVE', self.tree_src)
        self.assertIn('MISSING_LAYER_ALTERNATIVE', self.tree_src)
        self.assertIn('PINCH_DRAG_REQUIRED', self.tree_src)
        self.assertIn('nudgeSample', self.actions_src)
        self.assertIn('moveLayerDown', self.actions_src)
        self.assertIn('FoundationApp is not rewritten', self.plan_flat)
        self.assertIn('I-055 stays planned', self.plan_flat)
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertFalse(self.contract['finishedProductUiClaimed'])
        self.assertFalse(self.contract['playRecipeInvented'])
        self.assertFalse(self.contract['schemaV10Merged'])
        self.assertFalse(self.contract['i055MarkedComplete'])
        self.assertFalse(self.contract['i061MarkedComplete'])
        self.assertFalse(self.contract['v026GltfPreviewClaimed'])
        self.assertFalse(self.contract['nerfOr3dgsOpened'])
        self.assertFalse(self.contract['realDeviceScreenReaderClaimed'])
        self.assertFalse(self.contract['paidApiCalled'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertEqual(self.contract['inversePatchKind'], 'restoreSnapshot')
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_frozen_suites_and_already_official_art_contracts_stay(self):
        self.assertFalse(self.contract['frozenI025SuiteRewritten'])
        self.assertFalse(self.contract['frozenI055SuiteRewritten'])
        self.assertFalse(self.contract['foundationAppTestRewritten'])
        self.assertFalse(self.contract['lookThreeViewReopened'])
        self.assertFalse(self.contract['playVocabularyReopened'])
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
