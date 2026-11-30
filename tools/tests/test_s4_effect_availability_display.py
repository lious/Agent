"""3.90 EffectRegistry / transition availability display-only checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s4-effect-availability-display-v1'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class EffectAvailabilityDisplayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s4-effect-availability-display-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0288-s4-effect-availability-display.md').read_text()
        cls.src = (ROOT / 'packages/studio_document/lib/effect_availability_display.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}
        cls.i008_ra_sha = hashlib.sha256(
            cls.by['I-008']['remainingAcceptance'].encode()
        ).hexdigest()

    def test_increment_lands_display_only_without_opening_runtimes(self):
        self.assertEqual(self.contract['increment'], '3.90')
        self.assertEqual(self.contract['base'], 'a8f70a9d6bd8639ab2222d1642c8fd3eb0ddf93d')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['displayOnly'])
        self.assertFalse(self.contract['i008MarkedComplete'])
        self.assertEqual(self.by['I-008']['status'], 'partial')
        self.assertFalse(self.by['I-008']['fullTaskComplete'])
        self.assertIn('Increment 3.90', self.by['I-008']['implementedScope'])
        self.assertIn('Increment 3.90', self.by['I-008']['remainingScope'])
        self.assertEqual(
            self.i008_ra_sha,
            '892be4519be9822998032edca43842cef823bf0247068c7558c211b78e821cf8',
        )
        self.assertIn('class EffectAvailabilityDisplay', self.src)
        self.assertIn('FX_TECHNIQUE_NOT_ADMITTED', self.src)
        self.assertIn('FX_LUMA_WIPE_RUNTIME_CLOSED', self.src)
        self.assertIn('FX_FULL_FILTER_SUITE_NOT_SPECIFIED', self.src)
        self.assertIn('staticOpacity', self.src)
        self.assertIn('transform2dKeyframes', self.src)
        self.assertIn('crossDissolve', self.src)
        self.assertIn('lumaWipe', self.src)
        self.assertIn('不能称全部转场已实现', self.plan_flat)
        self.assertIn('enabled=false', self.plan)
        self.assertFalse(self.contract['fullFilterSuiteInvented'])
        self.assertFalse(self.contract['lumaWipeRuntimeOpened'])
        self.assertFalse(self.contract['lumaWipeEnabled'])
        self.assertFalse(self.contract['i059Opened'])
        self.assertFalse(self.contract['i060Opened'])
        self.assertFalse(self.contract['s4bOperatorsOpened'])
        self.assertFalse(self.contract['allTransitionsImplemented'])
        self.assertFalse(self.contract['i004AssetAttachOpened'])
        self.assertFalse(self.contract['widgetTreeInvented'])
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertFalse(self.contract['templateSlotDisplayReopened'])
        self.assertFalse(self.contract['imageDocumentOperatorsInvented'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To389'])
        self.assertTrue(self.contract['i008RemainingAcceptanceUnchanged'])
        self.assertEqual(self.by['I-025']['remainingAcceptance'], '恢复最后durable编辑；导出通过I-024。')
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-025', 'I-026', 'I-038'):
            self.assertEqual(self.by[tid]['status'], 'partial', tid)
            self.assertFalse(self.by[tid]['fullTaskComplete'], tid)
        for tid in ('I-035', 'I-055', 'I-059', 'I-060', 'I-061'):
            self.assertEqual(self.by[tid]['status'], 'planned', tid)
        self.assertFalse(self.contract['v006Passed'])
        self.assertFalse(self.contract['v014Passed'])
        self.assertFalse(self.contract['v020Passed'])
        self.assertFalse(self.contract['v026Passed'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_frozen_files_and_prior_contracts_stay(self):
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
