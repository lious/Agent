"""3.74 DEV generic model-pack install/update checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-model-pack-install-v1'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]
LIB = ROOT / 'packages/studio_model_install'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ModelPackInstallTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.i030 = next(item for item in cls.status['tasks'] if item['id'] == 'I-030')
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.adr = (ROOT / 'docs/adr/0273-s10-model-pack-install.md').read_text()
        cls.plan = (ROOT / 'docs/studio/spec/s10-model-pack-install-v1.md').read_text()
        cls.installer = (LIB / 'lib/src/installer.dart').read_text()
        cls.export = (LIB / 'lib/studio_model_install.dart').read_text()
        cls.codes = (LIB / 'lib/src/codes.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.adr_flat = ' '.join(cls.adr.replace('`', '').split())

    def test_increment_does_not_complete_i030_or_claim_real_inference(self):
        self.assertEqual(self.contract['increment'], '3.74')
        self.assertEqual(self.contract['base'], 'bd6c229b512af6cab5fb953c2b2440088f684e55')
        self.assertEqual(self.contract['kind'], 'dev-generic-model-pack-install-update')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['genericModuleSharedByFeatures'])
        self.assertTrue(self.contract['slicedResumeSupported'])
        self.assertTrue(self.contract['stagingBeforeInstalled'])
        self.assertTrue(self.contract['verifyBeforeInstalled'])
        self.assertTrue(self.contract['updateUsesSamePipeline'])
        self.assertTrue(self.contract['multiModelFeatureRequiresEveryPack'])
        self.assertTrue(self.contract['missingRequirementNamed'])
        self.assertTrue(self.contract['partialModelSetRefused'])
        self.assertTrue(self.contract['noSilentPackSubstitution'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['syntheticFixturesOnly'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertFalse(self.contract['v008ToV013Passed'])
        self.assertFalse(self.contract['v015ToV018Passed'])
        self.assertFalse(self.contract['loadReadyDrainUnloadImplemented'])
        self.assertFalse(self.contract['productionFtsRagClaimed'])
        self.assertFalse(self.contract['fts5IndexCreated'])
        self.assertFalse(self.contract['i036Fts5EnabledAssertionsRewritten'])
        self.assertFalse(self.contract['projectDocumentMutated'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['i030RemainsPartial'])
        self.assertTrue(self.contract['doesNotCompleteI030'])
        self.assertTrue(self.contract['i037RemainsPartial'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertFalse(self.i037['fullTaskComplete'])
        self.assertEqual(self.i037['status'], 'partial')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertFalse(self.i030['fullTaskComplete'])
        self.assertEqual(self.i030['status'], 'partial')
        self.assertIn('Increment 3.74', self.i030['implementedScope'])
        self.assertIn('Increment 3.74', self.i030['remainingScope'])
        self.assertIn('Increment 3.74', self.i030['remainingAcceptance'])
        self.assertIn('MODEL_NOT_INSTALLED', self.i030['remainingAcceptance'])
        self.assertIn('不据此把 I-030 标 complete', self.i030['remainingScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        for task_id in (
            'V-008', 'V-009', 'V-010', 'V-011', 'V-012', 'V-013',
            'V-015', 'V-016', 'V-017', 'V-018',
        ):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertEqual(item['status'], 'blocked', task_id)
            self.assertFalse(item['fullTaskComplete'], task_id)

    def test_plan_binds_generic_module_and_multi_model_gate(self):
        self.assertIn('one shared generic module', self.plan_flat)
        self.assertIn('must not invent its own', self.plan_flat)
        self.assertIn('every required pack is', self.plan_flat)
        self.assertIn('MODEL_NOT_INSTALLED', self.plan_flat)
        self.assertIn('must not run a', self.plan_flat)
        self.assertIn('partial model set', self.plan_flat)
        self.assertIn('must not automatically convert into a paid cloud job', self.plan_flat)
        self.assertIn('manual editing must still be possible', self.plan_flat)
        self.assertIn('update is not a second pipeline', self.plan_flat)
        self.assertIn('I-030 remains partial', self.plan_flat)
        self.assertIn('one shared generic module', self.adr_flat)
        self.assertIn('t167u', self.adr_flat)
        self.assertIn('t166u', self.adr_flat)
        self.assertIn('I-030 remains partial', self.adr_flat)
        self.assertIn('does not download production weights', self.adr_flat)

    def test_library_is_generic_and_keeps_frozen_files(self):
        blob = self.installer + self.export + self.codes
        self.assertIn('MODEL_NOT_INSTALLED', self.codes)
        self.assertIn('requireInstalledAll', self.installer)
        self.assertIn('missingPackIds', self.installer)
        self.assertIn('Future<ModelInstallRecord> update(', self.installer)
        self.assertIn('requiredPackIds', self.installer)
        self.assertNotIn('dart:io', blob)
        self.assertNotIn('craft_fts', blob)
        self.assertNotIn('fts5', blob.lower())
        self.assertTrue((LIB / 'test/model_pack_install_test.dart').is_file())
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
