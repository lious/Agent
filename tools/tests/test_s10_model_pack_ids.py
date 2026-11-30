"""3.77 official pack-id bindings and install-gate checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-model-pack-ids-v1'
IDS = ROOT / 'packages/studio_model_install/lib/src/pack_ids.dart'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ModelPackIdBindingTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s10-model-pack-ids-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0275-s10-model-pack-ids.md').read_text()
        cls.ids = IDS.read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')

    def test_increment_binds_named_models_and_does_not_invent_rnnoise(self):
        self.assertEqual(self.contract['increment'], '3.77')
        self.assertEqual(self.contract['base'], '1094420dff675bc5e5276c2ec99db0586f0967e2')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['officialAmendmentNotSilentRewrite'])
        self.assertTrue(self.contract['installDistinguishedFromAbi'])
        self.assertFalse(self.contract['readyGateAttached'])
        self.assertFalse(self.contract['runModelSurfaceInvented'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertIn('whisper-base@1.0.0', self.ids)
        self.assertIn('demucs-htdemucs@1.0.0', self.ids)
        self.assertIn('realesrgan-x4plus@1.0.0', self.ids)
        self.assertIn('kokoro-82m@1.0.0', self.ids)
        self.assertIn('cosyvoice2-0.5b@1.0.0', self.ids)
        self.assertIn('lama-big@1.0.0', self.ids)
        self.assertNotIn('rnnoise@', self.ids.lower())
        self.assertIn('RNNoise has no pack id', self.ids)
        self.assertIn('RNNoise is officially specified as built-in', self.plan_flat)
        self.assertIn('does not invent rnnoise@1.0.0', self.plan_flat.lower())
        self.assertIn('explicit official amendment', self.plan_flat)
        self.assertIn('does not invent a', self.plan_flat)
        self.assertIn('this increment does not attach one', self.plan_flat)
        self.assertIn('It does not attach a ready/load requirement', self.plan_flat)
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertFalse(self.contract['v014Passed'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374Or375'])
        self.assertTrue(self.contract['i043ToI050RemainPartial'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        for task_id in ('I-043', 'I-046', 'I-047', 'I-048', 'I-049', 'I-050'):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertEqual(item['status'], 'partial', task_id)
            self.assertFalse(item['fullTaskComplete'], task_id)
            self.assertIn('Increment 3.77', item['implementedScope'] + item['remainingScope'], task_id)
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
        self.assertIn('does not invent a run-model surface', self.adr)


if __name__ == '__main__':
    unittest.main()
