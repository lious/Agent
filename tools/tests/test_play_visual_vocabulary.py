"""3.87 play visual vocabulary DEV binding checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/play-visual-vocabulary-v1'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class PlayVisualVocabularyTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/play-visual-vocabulary-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0285-play-visual-vocabulary.md').read_text()
        cls.src = (ROOT / 'packages/studio_play/lib/play_visual_vocabulary.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_dev_vocabulary_without_playrecipe_or_schema_v10(self):
        self.assertEqual(self.contract['increment'], '3.87')
        self.assertEqual(self.contract['base'], 'fde381fc771d271903b878043e0335ffd4f5fbf7')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertEqual(self.by['I-025']['status'], 'partial')
        self.assertFalse(self.by['I-025']['fullTaskComplete'])
        self.assertEqual(self.by['I-025']['remainingAcceptance'], '恢复最后durable编辑；导出通过I-024。')
        self.assertIn('Increment 3.87', self.by['I-025']['implementedScope'])
        self.assertIn('Increment 3.87', self.by['I-025']['remainingScope'])
        self.assertEqual(self.by['I-038']['status'], 'partial')
        self.assertFalse(self.by['I-038']['fullTaskComplete'])
        self.assertIn('class PlayVisualVocabulary', self.src)
        self.assertIn('officialRoleCardBibleSlots', self.src)
        self.assertIn('motive', self.src)
        self.assertIn('emotionArc', self.src)
        self.assertIn('PlaySceneMarkerKind', self.src)
        self.assertIn('spaceCard', self.src)
        self.assertIn('propTag', self.src)
        self.assertIn('PLAY_FULL_SCRIPT_HIDDEN', self.src)
        self.assertIn('PLAY_MYSTERY_TRUTH_HIDDEN', self.src)
        self.assertIn('PLAY_ROLE_JOIN_IS_NOT_CONSENT', self.src)
        self.assertIn('PLAY_UNSUPPORTED_PROPOSAL', self.src)
        self.assertIn('角色牌', self.plan)
        self.assertIn('场景标记', self.plan)
        self.assertIn('脚本绑定', self.plan_flat)
        self.assertIn('PlayRecipe', self.plan)
        self.assertFalse(self.contract['playRecipeInvented'])
        self.assertFalse(self.contract['i038Opened'])
        self.assertFalse(self.contract['schemaV10Merged'])
        self.assertFalse(self.contract['rtcOpened'])
        self.assertFalse(self.contract['widgetTreeInvented'])
        self.assertFalse(self.contract['semanticTreeWidgetInvented'])
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertFalse(self.contract['lookThreeViewReopened'])
        self.assertFalse(self.contract['roleJoinGrantsPortraitOrVoiceConsent'])
        self.assertFalse(self.contract['storyEventDisguisedAsNle'])
        self.assertFalse(self.contract['projectDocumentMutated'])
        self.assertFalse(self.contract['i004AssetAttachOpened'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To386'])
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-035', 'I-055', 'I-059', 'I-061'):
            self.assertEqual(self.by[tid]['status'], 'planned', tid)
            self.assertFalse(self.by[tid]['fullTaskComplete'], tid)
        self.assertFalse(self.contract['v006Passed'])
        self.assertFalse(self.contract['v020Passed'])
        self.assertFalse(self.contract['v026Passed'])
        self.assertFalse(self.contract['productionFtsRagClaimed'])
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
