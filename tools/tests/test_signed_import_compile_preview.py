"""3.72 DEV SkillShelf compile preview/diff checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/signed-import-compile-preview-v1'
A6 = ROOT / 'docs/implementation/evidence/signed-import-app-a6-audit'
COMBINED = ROOT / 'docs/implementation/evidence/signed-import-app-combined'
LOAD = ROOT / 'docs/implementation/evidence/signed-import-load-v1'
RETRIEVE = ROOT / 'docs/implementation/evidence/signed-import-retrieve-v1'
IMPL = ROOT / 'docs/implementation/evidence/signed-import-install-impl-v1'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class SignedImportCompilePreviewTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.adr = (ROOT / 'docs/adr/0271-signed-import-compile-preview.md').read_text()
        cls.plan = (ROOT / 'docs/studio/spec/s8f-signed-import-compile-preview-v1.md').read_text()
        cls.a6 = json.loads((A6 / 'contract.json').read_text())
        cls.combined = json.loads((COMBINED / 'contract.json').read_text())
        cls.load = json.loads((LOAD / 'contract.json').read_text())
        cls.retrieve = json.loads((RETRIEVE / 'contract.json').read_text())
        cls.impl369 = json.loads((IMPL / 'contract.json').read_text())
        cls.preview = (ROOT / 'packages/studio_assets/lib/craft/signed_import/preview.dart').read_text()
        cls.importer = (ROOT / 'packages/studio_assets/lib/craft/signed_import/importer.dart').read_text()
        cls.web = (ROOT / 'packages/studio_assets/lib/studio_signed_skill_import_web.dart').read_text()

    def test_preview_does_not_complete_i037_or_claim_production_fts(self):
        self.assertEqual(self.contract['increment'], '3.72')
        self.assertEqual(self.contract['base'], '55794673be2cd87ae4e7b985d45ea4c1dae1492f')
        self.assertEqual(self.contract['kind'], 'dev-shelf-compile-preview-interface')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['acknowledgmentStillInstallsNothing'])
        self.assertFalse(self.contract['productionFtsRagClaimed'])
        self.assertFalse(self.contract['fts5IndexCreated'])
        self.assertFalse(self.contract['i036Fts5EnabledAssertionsRewritten'])
        self.assertFalse(self.contract['productionInstallationClaimed'])
        self.assertFalse(self.contract['productionPublisherRootsClaimed'])
        self.assertFalse(self.contract['crossNamespaceShareGrantInvented'])
        self.assertFalse(self.contract['projectDocumentMutated'])
        self.assertFalse(self.contract['craftProposalApplied'])
        self.assertFalse(self.contract['commandCoordinatorInvoked'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['i037RemainsPartial'])
        self.assertTrue(self.contract['doesNotCompleteI037'])
        self.assertTrue(self.contract['originalFtsRecallSentenceKept'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertFalse(self.i037['fullTaskComplete'])
        self.assertEqual(self.i037['status'], 'partial')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertIn('Increment 3.72', self.i037['remainingScope'])
        self.assertIn('does not close project application', self.i037['remainingScope'])
        self.assertIn('CommandCoordinator revision CAS', self.i037['remainingScope'])
        self.assertIn('Increment 3.72', self.i037['implementedScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_full_a6_stays_true_only_in_the_366_contract(self):
        self.assertTrue(self.a6['fullA6AcceptanceComplete'])
        self.assertEqual(self.a6['increment'], '3.66')
        self.assertFalse(self.combined['fullA6AcceptanceComplete'])
        self.assertTrue(self.contract['fullA6AcceptanceCompleteIn366Only'])
        self.assertTrue(self.load['implementationSliceLanded'])
        self.assertTrue(self.retrieve['implementationSliceLanded'])
        self.assertTrue(self.impl369['implementationSliceLanded'])
        self.assertNotEqual(self.contract.get('fullA6AcceptanceComplete', 'absent'), True)

    def test_plan_forbids_apply_and_keeps_ack_non_installing(self):
        self.assertIn('does not call CommandCoordinator or apply a CraftProposal', self.plan)
        self.assertIn('Acknowledgment still installs nothing', self.plan)
        self.assertIn('I-037 remains partial', self.plan)
        self.assertIn('It does not instantiate production FTS/RAG', self.plan)
        self.assertIn('Acknowledgment still installs nothing', self.adr)
        self.assertIn('does not apply a CraftProposal', self.adr)
        self.assertIn('does not instantiate production FTS/RAG', self.adr)
        self.assertIn('I-037 remains partial', self.adr)

    def test_runtime_has_no_fts_and_frozen_files_stay(self):
        blob = self.preview + self.importer
        self.assertNotIn('fts5', blob.lower())
        self.assertNotIn('craft_fts', blob)
        self.assertIn('SkillCompilePreview previewCompiled(', self.importer)
        self.assertIn('preview.dart', self.web)
        self.assertIn('load.dart', self.web)
        self.assertIn('retrieve.dart', self.web)
        self.assertNotIn('shelf_io.dart', self.web)
        self.assertTrue((ROOT / 'packages/studio_assets/test/skills/signed_import/preview_test.dart').is_file())
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)
