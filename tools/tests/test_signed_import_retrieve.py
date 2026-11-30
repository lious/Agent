"""3.70 DEV SkillShelf retrieve checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/signed-import-retrieve-v1'
A6 = ROOT / 'docs/implementation/evidence/signed-import-app-a6-audit'
COMBINED = ROOT / 'docs/implementation/evidence/signed-import-app-combined'
IMPL = ROOT / 'docs/implementation/evidence/signed-import-install-impl-v1'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class SignedImportRetrieveTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.adr = (ROOT / 'docs/adr/0269-signed-import-retrieve-interface.md').read_text()
        cls.plan = (ROOT / 'docs/studio/spec/s8f-signed-import-retrieve-v1.md').read_text()
        cls.a6 = json.loads((A6 / 'contract.json').read_text())
        cls.combined = json.loads((COMBINED / 'contract.json').read_text())
        cls.impl369 = json.loads((IMPL / 'contract.json').read_text())
        cls.retrieve = (ROOT / 'packages/studio_assets/lib/craft/signed_import/retrieve.dart').read_text()
        cls.importer = (ROOT / 'packages/studio_assets/lib/craft/signed_import/importer.dart').read_text()
        cls.web = (ROOT / 'packages/studio_assets/lib/studio_signed_skill_import_web.dart').read_text()

    def test_retrieve_does_not_complete_i037_or_claim_production_fts(self):
        self.assertEqual(self.contract['increment'], '3.70')
        self.assertEqual(self.contract['base'], '1b207458f5167f69fc1606292d137ec1c9eb9886')
        self.assertEqual(self.contract['kind'], 'dev-shelf-retrieve-interface')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['acknowledgmentStillInstallsNothing'])
        self.assertFalse(self.contract['productionFtsRagClaimed'])
        self.assertFalse(self.contract['fts5IndexCreated'])
        self.assertFalse(self.contract['i036Fts5EnabledAssertionsRewritten'])
        self.assertFalse(self.contract['productionInstallationClaimed'])
        self.assertFalse(self.contract['productionPublisherRootsClaimed'])
        self.assertFalse(self.contract['crossNamespaceShareGrantInvented'])
        self.assertFalse(self.contract['projectDocumentMutated'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['i037RemainsPartial'])
        self.assertTrue(self.contract['doesNotCompleteI037'])
        self.assertTrue(self.contract['originalFtsRecallSentenceKept'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertFalse(self.i037['fullTaskComplete'])
        self.assertEqual(self.i037['status'], 'partial')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertIn('Increment 3.70', self.i037['remainingScope'])
        self.assertIn('does not close production FTS/RAG', self.i037['remainingScope'])
        self.assertIn('Increment 3.70', self.i037['implementedScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_full_a6_stays_true_only_in_the_366_contract(self):
        self.assertTrue(self.a6['fullA6AcceptanceComplete'])
        self.assertEqual(self.a6['increment'], '3.66')
        self.assertFalse(self.combined['fullA6AcceptanceComplete'])
        self.assertTrue(self.contract['fullA6AcceptanceCompleteIn366Only'])
        self.assertTrue(self.impl369['implementationSliceLanded'])
        self.assertNotEqual(self.contract.get('fullA6AcceptanceComplete', 'absent'), True)

    def test_plan_forbids_fts5_and_keeps_ack_non_installing(self):
        self.assertIn('does not rewrite frozen I-036', self.plan)
        self.assertIn('does not create or query an FTS5 index', self.plan)
        self.assertIn('Acknowledgment still installs nothing', self.plan)
        self.assertIn('top 3', self.adr)
        self.assertIn('1200-byte', self.adr)
        self.assertIn('I-037 remains partial', self.adr)
        self.assertIn('does not instantiate production FTS/RAG', self.adr)

    def test_runtime_has_no_fts_and_frozen_files_stay(self):
        blob = self.retrieve + self.importer
        self.assertNotIn('fts5', blob.lower())
        self.assertNotIn('craft_fts', blob)
        self.assertIn('List<SkillKnowledgeHit> retrieve(', self.importer)
        self.assertIn('retrieve.dart', self.web)
        self.assertNotIn('shelf_io.dart', self.web)
        self.assertTrue((ROOT / 'packages/studio_assets/test/skills/signed_import/retrieve_test.dart').is_file())
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)
