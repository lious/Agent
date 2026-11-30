"""3.91 s4 P1/P2 speed-mapping display-only checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s4-speed-mapping-display-v1'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class SpeedMappingDisplayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s4-speed-mapping-display-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0289-s4-speed-mapping-display.md').read_text()
        cls.src = (ROOT / 'packages/studio_document/lib/speed_mapping_display.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_display_only_without_opening_runtimes(self):
        self.assertEqual(self.contract['increment'], '3.91')
        self.assertEqual(self.contract['base'], '30fe6c3fa8b19de7f817928addd892c9bcd26dd8')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['displayOnly'])
        self.assertFalse(self.contract['i007MarkedComplete'])
        self.assertEqual(self.by['I-007']['status'], 'partial')
        self.assertFalse(self.by['I-007']['fullTaskComplete'])
        self.assertEqual(self.by['I-007']['remainingAcceptance'], '')
        self.assertIn('Increment 3.91', self.by['I-007']['implementedScope'])
        self.assertIn('Increment 3.91', self.by['I-007']['remainingScope'])
        self.assertEqual(
            hashlib.sha256(self.by['I-008']['remainingAcceptance'].encode()).hexdigest(),
            '892be4519be9822998032edca43842cef823bf0247068c7558c211b78e821cf8',
        )
        self.assertIn('class SpeedMappingDisplay', self.src)
        self.assertIn('SPEED_UI_RATE_WINDOW', self.src)
        self.assertIn('SPEED_P2_NOT_POSITIVE_RATE', self.src)
        self.assertIn('SPEED_CURVE_EDITING_NOT_OPENED', self.src)
        self.assertIn('SPEED_REMAPPING_RUNTIME_CLOSED', self.src)
        self.assertIn('SPEED_NEST_RUNTIME_CLOSED', self.src)
        self.assertIn('uiConstantRateAvailable', self.src)
        self.assertIn('0.25..4x', self.plan_flat)
        self.assertIn('禁止转换成', self.plan_flat)
        self.assertIn('正速冒充', self.plan_flat)
        self.assertFalse(self.contract['i007RemappingRuntimeOpened'])
        self.assertFalse(self.contract['i007NestRuntimeOpened'])
        self.assertFalse(self.contract['p2ReverseImplemented'])
        self.assertFalse(self.contract['p2FreezeImplemented'])
        self.assertFalse(self.contract['p2SmoothImplemented'])
        self.assertFalse(self.contract['opticalFlowAdmitted'])
        self.assertFalse(self.contract['curvePointEditingOpened'])
        self.assertFalse(self.contract['presentedAsOrdinaryPositiveSpeed'])
        self.assertFalse(self.contract['v003Passed'])
        self.assertFalse(self.contract['lumaWipeRuntimeOpened'])
        self.assertFalse(self.contract['i059Opened'])
        self.assertFalse(self.contract['i060Opened'])
        self.assertFalse(self.contract['effectAvailabilityDisplayReopened'])
        self.assertFalse(self.contract['i010CaptionSafeAreaReopened'])
        self.assertFalse(self.contract['widgetTreeInvented'])
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To390'])
        self.assertTrue(self.contract['i007RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['i008RemainingAcceptanceUnchanged'])
        self.assertEqual(self.by['I-025']['remainingAcceptance'], '恢复最后durable编辑；导出通过I-024。')
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-007', 'I-008', 'I-025', 'I-026', 'I-038'):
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
