"""3.83 I-061 DEV Preview3DPort checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s12-i061-gltf-preview-port-v1'
V026 = ROOT / 'packages/studio_gltf_probe/test/graphics/untrusted_3d/v026_untrusted_resource_test.dart'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class I061GltfPreviewPortTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s12-i061-gltf-preview-port-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0281-s12-i061-gltf-preview-port.md').read_text()
        cls.src = (ROOT / 'packages/studio_graphics_3d/lib/preview_3d_port.dart').read_text()
        cls.v026 = V026.read_text()
        cls.ws = json.loads((ROOT / 'pubspec.yaml').read_text())
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.i061 = next(item for item in cls.status['tasks'] if item['id'] == 'I-061')
        cls.i035 = next(item for item in cls.status['tasks'] if item['id'] == 'I-035')
        cls.i055 = next(item for item in cls.status['tasks'] if item['id'] == 'I-055')
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.v026_task = next(item for item in cls.status['tasks'] if item['id'] == 'V-026')

    def test_increment_lands_dev_port_without_passing_v026(self):
        self.assertEqual(self.contract['increment'], '3.83')
        self.assertEqual(self.contract['base'], '1c703677d04a364a1329267a911e46dfff156f4e')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertEqual(self.i061['status'], 'planned')
        self.assertFalse(self.i061['fullTaskComplete'])
        self.assertIn('Increment 3.83', self.i061['implementedScope'] + self.i061['remainingScope'])
        self.assertEqual(self.i035['status'], 'planned')
        self.assertEqual(self.i055['status'], 'planned')
        self.assertIn('class Preview3DPort', self.src)
        self.assertIn('UntrustedGltfAdmission', self.src)
        self.assertIn('ARCHIVE_EXTERNAL_FETCH', self.src)
        self.assertIn('V026_GATE_UNMET', self.src)
        self.assertIn('packages/studio_graphics_3d', self.ws['workspace'])
        self.assertIn('I-061 stays planned', self.plan_flat)
        self.assertFalse(self.contract['v026GltfPreviewGateMet'])
        self.assertFalse(self.contract['gltfRuntimeInvented'])
        self.assertFalse(self.contract['nerfOpened'])
        self.assertFalse(self.contract['frozenV026SuiteRewritten'])
        self.assertIn('does not start I-061', self.v026)
        self.assertEqual(self.v026_task['status'], 'partial')
        self.assertFalse(self.v026_task['fullTaskComplete'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertFalse(self.contract['v020Passed'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To382'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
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
