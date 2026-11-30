"""3.78 model-pack verify license and untrusted-format checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-model-pack-verify-license-v1'
LIB = ROOT / 'packages/studio_model_install'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ModelPackVerifyLicenseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s10-model-pack-verify-license-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0276-s10-model-pack-verify-license.md').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.i030 = next(item for item in cls.status['tasks'] if item['id'] == 'I-030')
        cls.i042 = next(item for item in cls.status['tasks'] if item['id'] == 'I-042')
        cls.codes = (LIB / 'lib/src/codes.dart').read_text()
        cls.license = (LIB / 'lib/src/license.dart').read_text()

    def test_increment_binds_license_warning_and_untrusted_format(self):
        self.assertEqual(self.contract['increment'], '3.78')
        self.assertEqual(self.contract['base'], 'fb0ca43a85f28c4d60a1db3303545f1453706864')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['licenseGapIsWarningNotBlock'])
        self.assertTrue(self.contract['doesNotFabricateGrant'])
        self.assertTrue(self.contract['untrustedFormatHardBlock'])
        self.assertTrue(self.contract['quotaRemainsInstallV1DiskBudget'])
        self.assertFalse(self.contract['readyGateAttached'])
        self.assertFalse(self.contract['runModelSurfaceInvented'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374Or375Or377'])
        self.assertIn('LICENSE_EVIDENCE_MISSING', self.codes)
        self.assertIn('COMMERCIAL_LICENSE_REQUIRED', self.codes)
        self.assertIn('UNTRUSTED_MODEL_PACK_FORMAT', self.codes)
        self.assertIn('allow_with_warning', self.plan_flat)
        self.assertIn('does not mint a grant', self.plan_flat)
        self.assertIn('UNTRUSTED_MODEL_PACK_FORMAT', self.plan_flat)
        self.assertIn('does not invent a second quota type', self.plan_flat)
        self.assertIn('allow_with_warning', self.adr)
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertEqual(self.i030['status'], 'partial')
        self.assertFalse(self.i030['fullTaskComplete'])
        self.assertIn('Increment 3.78', self.i030['implementedScope'])
        self.assertEqual(self.i042['status'], 'partial')
        self.assertFalse(self.i042['fullTaskComplete'])
        self.assertEqual(self.i042.get('remainingAcceptance') or '', '')
        self.assertIn('Increment 3.78', self.i042['implementedScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        for task_id in (
            'V-008', 'V-009', 'V-010', 'V-011', 'V-012', 'V-013', 'V-014',
            'V-015', 'V-016', 'V-017', 'V-018',
        ):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertIn(item['status'], ('blocked', 'planned'), task_id)
            self.assertFalse(item['fullTaskComplete'], task_id)

    def test_frozen_files_and_prior_contracts_stay(self):
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)
        self.assertTrue((LIB / 'test/model_pack_verify_license_test.dart').is_file())
        self.assertIn('assessModelPackLicense', self.license)
        self.assertIn('refuseUntrustedModelPackFormat', self.license)


if __name__ == '__main__':
    unittest.main()
