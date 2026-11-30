"""3.69 runtime-tree amendment and DEV SkillShelf implementation checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/signed-import-install-impl-v1'
PLAN = ROOT / 'docs/implementation/evidence/signed-import-install-v1'
A6 = ROOT / 'docs/implementation/evidence/signed-import-app-a6-audit'
COMBINED = ROOT / 'docs/implementation/evidence/signed-import-app-combined'
RESIDUAL = ROOT / 'docs/implementation/evidence/i037-residual-inventory'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class SignedImportInstallImplTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.plan368 = json.loads((PLAN / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.adr = (ROOT / 'docs/adr/0268-runtime-tree-diff-amendment.md').read_text()
        cls.a6 = json.loads((A6 / 'contract.json').read_text())
        cls.combined = json.loads((COMBINED / 'contract.json').read_text())
        cls.residual = json.loads((RESIDUAL / 'contract.json').read_text())
        cls.importer = (ROOT / 'packages/studio_assets/lib/craft/signed_import/importer.dart').read_text()
        cls.web = (ROOT / 'packages/studio_assets/lib/studio_signed_skill_import_web.dart').read_text()
        cls.native = (ROOT / 'packages/studio_assets/lib/studio_signed_skill_import.dart').read_text()

    def test_implementation_does_not_complete_i037_or_claim_production(self):
        self.assertEqual(self.contract['increment'], '3.69')
        self.assertEqual(self.contract['base'], '4b1a85504e164ac304e282b34342cb1e47e24615')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['runtimeTreeAssertionsAmendedToIncrementScope'])
        self.assertTrue(self.contract['historical368ContractUnchanged'])
        self.assertTrue(self.contract['acknowledgmentStillInstallsNothing'])
        self.assertFalse(self.contract['productionInstallationClaimed'])
        self.assertFalse(self.contract['productionPublisherRootsClaimed'])
        self.assertFalse(self.contract['productionFtsRagClaimed'])
        self.assertFalse(self.contract['crossNamespaceShareGrantInvented'])
        self.assertFalse(self.contract['projectDocumentMutated'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertFalse(self.contract['i036Fts5EnabledAssertionsRewritten'])
        self.assertTrue(self.contract['i037RemainsPartial'])
        self.assertTrue(self.contract['doesNotCompleteI037'])
        self.assertTrue(self.contract['doesNotCompleteProgramOrT4'])
        self.assertTrue(self.contract['i037RemainingAcceptanceUnchanged'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertFalse(self.i037['fullTaskComplete'])
        self.assertEqual(self.i037['status'], 'partial')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertIn('Increment 3.69', self.i037['remainingScope'])
        self.assertIn('does not close production installation', self.i037['remainingScope'])
        self.assertIn('Increment 3.69', self.i037['implementedScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        # 3.68 remains historically plan-only.
        self.assertFalse(self.plan368['implementationSliceLanded'])
        self.assertEqual(self.plan368['kind'], 'official-plan-supplement-only')

    def test_full_a6_stays_true_only_in_the_366_contract(self):
        self.assertTrue(self.a6['fullA6AcceptanceComplete'])
        self.assertEqual(self.a6['increment'], '3.66')
        self.assertFalse(self.combined['fullA6AcceptanceComplete'])
        self.assertTrue(self.contract['fullA6AcceptanceCompleteIn366Only'])
        self.assertTrue(self.contract['frozen365FullA6RemainsFalse'])
        self.assertNotEqual(self.contract.get('fullA6AcceptanceComplete', 'absent'), True)

    def test_amendment_scopes_runtime_diffs_and_keeps_current_tree_hashes(self):
        self.assertIn('increment-local', self.adr)
        self.assertIn('<base> <landed>', self.adr)
        self.assertIn('LICENSE.core hash checks', self.adr)
        # suite sources now pass both the historical base and landed SHAs
        pairs = {
            'tools/tests/test_signed_import_a6_audit.py': (
                '0d1c66a8dacafc085681f47bdecb56fce7b206c2',
                '4f8f0996ab9c228585f3878c638276662d3f12fe',
            ),
            'tools/tests/test_signed_import_residual_inventory.py': (
                '4f8f0996ab9c228585f3878c638276662d3f12fe',
                '501d6859ed9a634562270f05d374b9594f4a250a',
            ),
            'tools/tests/test_signed_import_combined.py': (
                '113ea94fd84106d5d624f9885fe3dc530a2c8d15',
                '0d1c66a8dacafc085681f47bdecb56fce7b206c2',
            ),
            'tools/tests/test_signed_import_combined_plan.py': (
                '79109119861569d1b32093f8ba2f0ad67f7ba58d',
                '113ea94fd84106d5d624f9885fe3dc530a2c8d15',
            ),
            'tools/tests/test_signed_import_install.py': (
                '501d6859ed9a634562270f05d374b9594f4a250a',
                '4b1a85504e164ac304e282b34342cb1e47e24615',
            ),
        }
        for rel, (base, landed) in pairs.items():
            text = (ROOT / rel).read_text()
            self.assertIn(base, text, rel)
            self.assertIn(landed, text, rel)
            # Unbounded current-tree runtime diffs are no longer used.
            self.assertNotIn(
                f"['git', 'diff', '--name-only', '{base}'],",
                text,
                rel,
            )
        unchanged = self.contract['unchangedFiles']
        for rel, digest in unchanged.items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)

    def test_runtime_keeps_opt_in_shelf_and_separate_install_gesture(self):
        self.assertIn('acknowledgment still installs nothing', self.importer)
        self.assertIn('ImportInstallGesture', self.importer)
        self.assertIn('explicitInstallConsent', self.importer)
        self.assertIn("importFailure('INSTALL_REFUSED'", self.importer)
        self.assertIn('shelf_io.dart', self.native)
        self.assertNotIn('shelf_io.dart', self.web)
        self.assertIn('shelf.dart', self.web)
        self.assertTrue((ROOT / 'packages/studio_assets/lib/craft/signed_import/shelf.dart').is_file())
        self.assertTrue((ROOT / 'packages/studio_assets/test/skills/signed_import/installer_test.dart').is_file())
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
