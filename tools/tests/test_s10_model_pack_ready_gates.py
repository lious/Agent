"""3.79 remaining pack ids and ready-gate checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-model-pack-ready-gates-v1'
IDS = ROOT / 'packages/studio_model_install/lib/src/pack_ids.dart'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ModelPackReadyGateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s10-model-pack-ready-gates-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0277-s10-model-pack-ready-gates.md').read_text()
        cls.ids = IDS.read_text()
        cls.installer = (ROOT / 'packages/studio_model_install/lib/src/installer.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')

    def test_increment_binds_remaining_ids_and_ready_gates(self):
        self.assertEqual(self.contract['increment'], '3.79')
        self.assertEqual(self.contract['base'], 'e5fe328f7195472f269913a8039a3282ca4f6a57')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['officialAmendmentNotSilentRewrite'])
        self.assertTrue(self.contract['readyGateAttached'])
        self.assertFalse(self.contract['runModelSurfaceInvented'])
        self.assertTrue(self.contract['existingOfficialEntrypointsAreDevRunModelPaths'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertIn('deepfilternet3@1.0.0', self.ids)
        self.assertIn('scunet-color-real-psnr@1.0.0', self.ids)
        self.assertIn('cosyvoice3-0.5b-2512@1.0.0', self.ids)
        self.assertIn('openvoice-v2@1.0.0', self.ids)
        self.assertIn('qwen3-1.7b@1.0.0', self.ids)
        self.assertNotIn('rnnoise@', self.ids.lower())
        self.assertIn('RNNoise has no pack id', self.ids)
        self.assertIn('void requireReadyPack(', self.installer)
        self.assertIn('MODEL_PACK_NOT_READY', self.plan_flat)
        self.assertIn('Install is checked first', self.plan_flat)
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To378'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        for task_id in ('I-043', 'I-046', 'I-047', 'I-048', 'I-049', 'I-050', 'I-030', 'I-042'):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertEqual(item['status'], 'partial', task_id)
            self.assertFalse(item['fullTaskComplete'], task_id)
            self.assertIn('Increment 3.79', item['implementedScope'] + item['remainingScope'], task_id)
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
        self.assertIn('ready', self.adr)


if __name__ == '__main__':
    unittest.main()
