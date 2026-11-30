"""3.75 DEV model-pack lifecycle and memory-budget checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-model-pack-lifecycle-v1'
EV374 = ROOT / 'docs/implementation/evidence/s10-model-pack-install-v1'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]
LIB = ROOT / 'packages/studio_model_install'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ModelPackLifecycleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.i030 = next(item for item in cls.status['tasks'] if item['id'] == 'I-030')
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.adr = (ROOT / 'docs/adr/0274-s10-model-pack-lifecycle.md').read_text()
        cls.plan = (ROOT / 'docs/studio/spec/s10-model-pack-lifecycle-v1.md').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.adr_flat = ' '.join(cls.adr.replace('`', '').split())
        cls.lifecycle = (LIB / 'lib/src/lifecycle.dart').read_text()
        cls.memory = (LIB / 'lib/src/memory.dart').read_text()
        cls.codes = (LIB / 'lib/src/codes.dart').read_text()
        cls.prior = json.loads((EV374 / 'contract.json').read_text())

    def test_increment_does_not_complete_i030_or_claim_real_inference(self):
        self.assertEqual(self.contract['increment'], '3.75')
        self.assertEqual(self.contract['base'], '461bd043d29451e96da0327257e1e3461a54b02c')
        self.assertEqual(self.contract['kind'], 'dev-model-pack-lifecycle-memory-budget')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['pointerStatesIndependent'])
        self.assertTrue(self.contract['busyMustNotUnloadPointer'])
        self.assertTrue(self.contract['peakRamIsWeightsKvTempMediaPanel'])
        self.assertTrue(self.contract['fileSizeIsNotPeakRam'])
        self.assertTrue(self.contract['multiModelReadyGateInForce'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['syntheticFixturesOnly'])
        self.assertTrue(self.contract['declaredAccountsOnly'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realWeightsMappedIntoProcessMemory'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertFalse(self.contract['profilerSurfaceInvented'])
        self.assertFalse(self.contract['v008ToV013Passed'])
        self.assertFalse(self.contract['v015ToV018Passed'])
        self.assertFalse(self.contract['productionFtsRagClaimed'])
        self.assertFalse(self.contract['i036Fts5EnabledAssertionsRewritten'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374'])
        self.assertEqual(self.prior['increment'], '3.74')
        self.assertTrue(self.contract['i030RemainsPartial'])
        self.assertTrue(self.contract['i037RemainsPartial'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertFalse(self.i037['fullTaskComplete'])
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertFalse(self.i030['fullTaskComplete'])
        self.assertEqual(self.i030['status'], 'partial')
        self.assertIn('Increment 3.75', self.i030['implementedScope'])
        self.assertIn('Increment 3.75', self.i030['remainingScope'])
        self.assertIn('Increment 3.75', self.i030['remainingAcceptance'])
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

    def test_plan_binds_independent_states_and_budget(self):
        self.assertIn('independent states', self.plan_flat)
        self.assertIn('busy must not unload the pointer', self.plan_flat)
        self.assertIn('File size must not be used as peak RAM', self.plan_flat)
        self.assertIn('weights, KV, temporary buffers, and the media panel', self.plan_flat)
        self.assertIn('MODEL_PACK_BUSY', self.plan_flat)
        self.assertIn('MODEL_PACK_NOT_READY', self.plan_flat)
        self.assertIn('must not run a partial set', self.plan_flat)
        self.assertIn('must not be auto-promoted to a paid cloud job', self.plan_flat)
        self.assertIn('I-030 remains partial', self.plan_flat)
        self.assertIn('independent pointer states', self.adr_flat)
        self.assertIn('never file size', self.adr_flat)
        self.assertIn('I-030 remains partial', self.adr_flat)

    def test_library_keeps_frozen_files_and_has_no_runtime(self):
        blob = self.lifecycle + self.memory + self.codes
        self.assertIn('MODEL_PACK_BUSY', self.codes)
        self.assertIn('MODEL_PACK_NOT_READY', self.codes)
        self.assertIn('MODEL_PACK_MEMORY_INSUFFICIENT', self.codes)
        self.assertIn('peakRamBytes', self.memory)
        self.assertIn('enum ModelPointerState', self.lifecycle)
        self.assertNotIn('dart:io', blob)
        self.assertNotIn('llama', blob.lower())
        self.assertNotIn('craft_fts', blob)
        self.assertNotIn('fts5', blob.lower())
        self.assertTrue((LIB / 'test/model_pack_lifecycle_test.dart').is_file())
        self.assertTrue((LIB / 'test/model_pack_install_test.dart').is_file())
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
