"""3.89 TemplateSlot safeRect / license / pin-upgrade display-only checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s4a-template-slot-display-v1'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class TemplateSlotDisplayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s4a-template-slot-display-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0287-s4a-template-slot-display.md').read_text()
        cls.src = (ROOT / 'packages/studio_image_editor/lib/template_prefab_display.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_display_only_without_completing_i026(self):
        self.assertEqual(self.contract['increment'], '3.89')
        self.assertEqual(self.contract['base'], '00850f4464845d9bd8f24e4966d47964b6b71772')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['displayOnly'])
        self.assertFalse(self.contract['i026MarkedComplete'])
        self.assertEqual(self.by['I-026']['status'], 'partial')
        self.assertFalse(self.by['I-026']['fullTaskComplete'])
        self.assertIn('Increment 3.89', self.by['I-026']['implementedScope'])
        self.assertIn('Increment 3.89', self.by['I-026']['remainingScope'])
        self.assertIn(
            '不据此把 I-026 标 complete。',
            self.by['I-026']['remainingAcceptance'],
        )
        self.assertIn('class TemplatePrefabDisplay', self.src)
        self.assertIn('SAFE_RECT_OUTSIDE_CANVAS', self.src)
        self.assertIn('SELECTION_IS_NOT_REDISTRIBUTION', self.src)
        self.assertIn('PIN_UPGRADE_REQUIRES_EXPLICIT_CONFIRMATION', self.src)
        self.assertIn('safeRectLiesInsideCanvas', self.src)
        self.assertIn('presentLicense', self.src)
        self.assertIn('presentPinUpgrade', self.src)
        self.assertIn('safeRect位于模板画布内', self.plan_flat)
        self.assertIn('选用不代表可公开再分发', self.plan_flat)
        self.assertFalse(self.contract['imageDocumentOperatorsInvented'])
        self.assertFalse(self.contract['s4bOperatorsOpened'])
        self.assertFalse(self.contract['i004AssetAttachOpened'])
        self.assertFalse(self.contract['v003Passed'])
        self.assertFalse(self.contract['widgetTreeInvented'])
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertFalse(self.contract['presentedAsStickerProduct'])
        self.assertFalse(self.contract['pinUpgradeApplied'])
        self.assertFalse(self.contract['safeRectSilentlyClamped'])
        self.assertFalse(self.contract['voiceProfileDisplayReopened'])
        self.assertFalse(self.contract['playVocabularyReopened'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To388'])
        self.assertEqual(self.by['I-025']['remainingAcceptance'], '恢复最后durable编辑；导出通过I-024。')
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-025', 'I-038'):
            self.assertEqual(self.by[tid]['status'], 'partial', tid)
            self.assertFalse(self.by[tid]['fullTaskComplete'], tid)
        for tid in ('I-035', 'I-055', 'I-059', 'I-061'):
            self.assertEqual(self.by[tid]['status'], 'planned', tid)
        self.assertFalse(self.contract['v006Passed'])
        self.assertFalse(self.contract['v014Passed'])
        self.assertFalse(self.contract['v020Passed'])
        self.assertFalse(self.contract['v026Passed'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_frozen_files_and_prior_contracts_stay(self):
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
