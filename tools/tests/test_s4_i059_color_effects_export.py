"""3.84 I-059 DEV ColorEffectsPack and HDR ExportProfile checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s4-i059-color-effects-export-v1'
V006 = ROOT / 'packages/studio_color_probe/test/color/advanced/v006_color_pipeline_test.dart'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class I059ColorEffectsExportTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s4-i059-color-effects-export-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0282-s4-i059-color-effects-export.md').read_text()
        cls.src = (ROOT / 'packages/studio_color_effects/lib/color_effects.dart').read_text()
        cls.v006 = V006.read_text()
        cls.ws = json.loads((ROOT / 'pubspec.yaml').read_text())
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_dev_export_without_passing_v006(self):
        self.assertEqual(self.contract['increment'], '3.84')
        self.assertEqual(self.contract['base'], '1718d3bb1c066965d447e85f80745c42ed53caa4')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertEqual(self.by['I-059']['status'], 'planned')
        self.assertFalse(self.by['I-059']['fullTaskComplete'])
        self.assertIn('Increment 3.84', self.by['I-059']['implementedScope'] + self.by['I-059']['remainingScope'])
        for tid in ('I-035', 'I-055', 'I-061'):
            self.assertEqual(self.by[tid]['status'], 'planned', tid)
            self.assertFalse(self.by[tid]['fullTaskComplete'], tid)
        self.assertIn('class ColorEffectsPack', self.src)
        self.assertIn('class HdrExportProfile', self.src)
        self.assertIn('TONEMAP_CONFIRMATION_REQUIRED', self.src)
        self.assertIn('ColorPipelineAdmission', self.src)
        self.assertNotIn('startI059()', self.src)
        self.assertIn('packages/studio_color_effects', self.ws['workspace'])
        self.assertIn('I-059 stays planned', self.plan_flat)
        self.assertIn('color_pipeline.cpp stays unopened', self.plan_flat)
        self.assertFalse(self.contract['v006AdvancedColorGateMet'])
        self.assertFalse(self.contract['hdrRuntimeInvented'])
        self.assertFalse(self.contract['lutRuntimeInvented'])
        self.assertFalse(self.contract['nativeColorPipelineOpened'])
        self.assertFalse(self.contract['frozenV006SuiteRewritten'])
        self.assertIn('does not start I-059', self.v006)
        self.assertEqual(self.by['V-006']['status'], 'partial')
        self.assertFalse(self.by['V-006']['fullTaskComplete'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertFalse(self.contract['v020Passed'])
        self.assertFalse(self.contract['v026Passed'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To383'])
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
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
