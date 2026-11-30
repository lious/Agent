"""3.68 official durable-installation plan-supplement checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/signed-import-install-v1'
A6 = ROOT / 'docs/implementation/evidence/signed-import-app-a6-audit'
COMBINED = ROOT / 'docs/implementation/evidence/signed-import-app-combined'
RESIDUAL = ROOT / 'docs/implementation/evidence/i037-residual-inventory'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class SignedImportInstallPlanTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.adr = (ROOT / 'docs/adr/0267-signed-import-install-interface.md').read_text()
        cls.plan = (ROOT / 'docs/studio/spec/s8f-signed-import-install-v1.md').read_text()
        cls.acceptance = (ROOT / 'docs/studio/spec/s8f-signed-import-app-acceptance-v1.md').read_text()
        cls.signed = (ROOT / 'docs/studio/spec/s8f-signed-import-v1.md').read_text()
        cls.a6 = json.loads((A6 / 'contract.json').read_text())
        cls.combined = json.loads((COMBINED / 'contract.json').read_text())
        cls.residual = json.loads((RESIDUAL / 'contract.json').read_text())

    def test_plan_supplement_does_not_complete_i037_or_claim_production(self):
        self.assertEqual(self.contract['increment'], '3.68')
        self.assertEqual(self.contract['base'], '501d6859ed9a634562270f05d374b9594f4a250a')
        self.assertEqual(self.contract['kind'], 'official-plan-supplement-only')
        self.assertFalse(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['implementationDeferredForFrozenRuntimeTreeAssertions'])
        self.assertTrue(self.contract['acknowledgmentStillInstallsNothing'])
        self.assertFalse(self.contract['productionInstallationClaimed'])
        self.assertFalse(self.contract['productionPublisherRootsClaimed'])
        self.assertFalse(self.contract['productionFtsRagClaimed'])
        self.assertFalse(self.contract['crossNamespaceShareGrantInvented'])
        self.assertFalse(self.contract['projectDocumentMutated'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertFalse(self.contract['i036Fts5EnabledAssertionsRewritten'])
        self.assertFalse(self.contract['frozenRuntimeTreeAssertionsRewritten'])
        self.assertTrue(self.contract['i037RemainsPartial'])
        self.assertTrue(self.contract['doesNotCompleteI037'])
        self.assertTrue(self.contract['doesNotCompleteProgramOrT4'])
        self.assertTrue(self.contract['i037RemainingAcceptanceUnchanged'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertFalse(self.i037['fullTaskComplete'])
        self.assertEqual(self.i037['status'], 'partial')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertIn('Increment 3.68', self.i037['remainingScope'])
        self.assertIn('does not close production installation', self.i037['remainingScope'])
        self.assertIn('Increment 3.68', self.i037['implementedScope'])
        self.assertIn('lands the official binding only', self.i037['implementedScope'])
        self.assertNotIn('A verified pack may be installed only', self.i037['implementedScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_full_a6_stays_true_only_in_the_366_contract(self):
        self.assertTrue(self.a6['fullA6AcceptanceComplete'])
        self.assertEqual(self.a6['increment'], '3.66')
        self.assertFalse(self.combined['fullA6AcceptanceComplete'])
        self.assertTrue(self.contract['fullA6AcceptanceCompleteIn366Only'])
        self.assertTrue(self.contract['frozen365FullA6RemainsFalse'])
        self.assertNotEqual(self.contract.get('fullA6AcceptanceComplete', 'absent'), True)
        self.assertEqual(self.residual['increment'], '3.67')
        self.assertFalse(self.residual['implementationSliceLanded'])
        self.assertTrue(any('durable installation' in row for row in self.residual['doNotOpen']))

    def test_plan_and_adr_keep_ack_non_installing_and_record_the_blocker(self):
        self.assertIn('Acknowledgment still installs nothing', self.adr)
        self.assertIn('official plan supplement only', self.adr)
        self.assertIn('Implementation is specified and not landed', self.adr)
        self.assertIn('empty `git diff`', self.adr)
        self.assertIn('Acknowledgment cannot grant tools', self.plan)
        self.assertIn('SKILL_IMPORT_INSTALL_REFUSED', self.plan)
        self.assertIn('unsignedUntrusted', self.plan)
        self.assertIn('does not enlarge installedAllowlist', self.plan)
        self.assertIn('not a production library', self.plan)
        self.assertIn('why this increment lands the binding only', self.plan)
        self.assertIn('test_signed_import_a6_audit.py', self.plan)
        self.assertIn('0d1c66a8dacafc085681f47bdecb56fce7b206c2', self.plan)
        self.assertIn('Increment 3.68', self.acceptance)
        self.assertIn('Acknowledgment still installs nothing', self.acceptance)
        self.assertIn('lands the official binding only', self.acceptance)
        self.assertIn('Increment 3.68', self.signed)
        self.assertIn('Preview acknowledgment still installs nothing', self.signed)
        self.assertIn('officializes', self.signed)
        self.assertIn('DEV SkillShelf interface only', self.signed)
        self.assertIn('does not land runtime code', self.signed)

    def test_frozen_fts_license_and_runtime_tree_were_not_rewritten(self):
        self.assertFalse(self.contract['i036Fts5EnabledAssertionsRewritten'])
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        unchanged = self.contract['unchangedFiles']
        for rel, digest in unchanged.items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)
        # Increment-local historical evidence: 3.68 itself edited no runtime
        # tree and did not land shelf sources. This is not a freeze of later
        # official packages/ work (ADR 0268).
        landed = '4b1a85504e164ac304e282b34342cb1e47e24615'
        changed = subprocess.check_output(
            ['git', 'diff', '--name-only',
             '501d6859ed9a634562270f05d374b9594f4a250a', landed],
            cwd=ROOT, text=True,
        )
        names = changed.splitlines()
        runtime_prefixes = ('apps/', 'packages/', 'native/', 'fixtures/', 'pubspec.lock')
        runtime = [line for line in names if line.startswith(runtime_prefixes)]
        self.assertEqual(runtime, [], runtime)
        self.assertNotIn('packages/studio_assets/third_party/sodium_web/LICENSE.core', names)
        self.assertEqual(
            subprocess.check_output(
                ['git', 'diff', '--name-only',
                 '501d6859ed9a634562270f05d374b9594f4a250a', '--',
                 'packages/studio_assets/third_party/sodium_web/LICENSE.core'],
                cwd=ROOT, text=True,
            ).strip(),
            '',
        )
        for rel in (
            'packages/studio_assets/lib/craft/signed_import/shelf.dart',
            'packages/studio_assets/lib/craft/signed_import/shelf_io.dart',
            'packages/studio_assets/test/skills/signed_import/installer_test.dart',
        ):
            self.assertEqual(
                subprocess.check_output(
                    ['git', 'ls-tree', '--name-only', landed, rel],
                    cwd=ROOT, text=True,
                ).strip(),
                '',
                rel,
            )
