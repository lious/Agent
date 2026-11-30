"""3.85 FilmCraft DEV operator mapping checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s8f-filmcraft-operator-mapping-v1'
PREVIEW = ROOT / 'packages/studio_assets/test/skills/signed_import/preview_test.dart'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class FilmCraftOperatorMappingTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s8f-filmcraft-operator-mapping-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0283-s8f-filmcraft-operator-mapping.md').read_text()
        cls.src = (ROOT / 'packages/studio_assets/lib/craft/signed_import/operator_mapping.dart').read_text()
        cls.importer = (ROOT / 'packages/studio_assets/lib/craft/signed_import/importer.dart').read_text()
        cls.preview_src = (ROOT / 'packages/studio_assets/lib/craft/signed_import/preview.dart').read_text()
        cls.preview_test = PREVIEW.read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_dev_mapping_without_applying(self):
        self.assertEqual(self.contract['increment'], '3.85')
        self.assertEqual(self.contract['base'], 'fde92580800c5c52511c65dcd5bec1e20f639648')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertEqual(self.by['I-037']['status'], 'partial')
        self.assertFalse(self.by['I-037']['fullTaskComplete'])
        self.assertIn('Increment 3.85', self.by['I-037']['implementedScope'])
        self.assertIn('Increment 3.85', self.by['I-037']['remainingScope'])
        self.assertIn('class FilmCraftOperatorMap', self.src)
        self.assertIn('mapFilmCraftOperators', self.src)
        self.assertIn('mapCompiledOperators', self.importer)
        self.assertIn('promptSuggestion', self.src)
        self.assertIn('reviewedCommandProposal', self.src)
        self.assertIn('generateCandidateProposal', self.src)
        self.assertIn('existingSchedulerReuse', self.src)
        self.assertIn('softCameraControl', self.src)
        self.assertIn('paidGenerationStarted', self.src)
        self.assertIn('autoPromotedToCloud', self.src)
        self.assertIn('PLAN_INVALID', self.plan)
        self.assertIn('previewCompiled contract unchanged', self.plan_flat)
        self.assertIn('does not start paid generation', self.plan_flat)
        self.assertFalse(self.contract['craftProposalApplied'])
        self.assertFalse(self.contract['commandCoordinatorInvoked'])
        self.assertFalse(self.contract['paidGenerationStarted'])
        self.assertFalse(self.contract['autoPromotedToCloud'])
        self.assertFalse(self.contract['newPluginRegistered'])
        self.assertFalse(self.contract['physicalCameraControlClaimed'])
        self.assertFalse(self.contract['projectDocumentMutated'])
        self.assertTrue(self.contract['previewCompiledContractUnchanged'])
        self.assertIn('editPatchGroups = const []', self.preview_src)
        self.assertIn('commands = const []', self.preview_src)
        self.assertIn("expect(preview.editPatchGroups, isEmpty)", self.preview_test)
        self.assertIn("expect(preview.commands, isEmpty)", self.preview_test)
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To384'])
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-035', 'I-055', 'I-059', 'I-061'):
            self.assertEqual(self.by[tid]['status'], 'planned', tid)
            self.assertFalse(self.by[tid]['fullTaskComplete'], tid)
        self.assertEqual(self.by['V-006']['status'], 'partial')
        self.assertFalse(self.by['V-006']['fullTaskComplete'])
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
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
