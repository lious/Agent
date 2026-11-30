"""3.97 I-012 Save As copy and relocate admission checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/i012-save-as-copy'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class SaveAsCopyAdmissionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s5b-save-as-copy-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0292-s5b-save-as-copy.md').read_text()
        cls.src = (ROOT / 'packages/studio_save_as_copy_probe/lib/save_as_copy_admission.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_admission_without_reopening_prior_slices(self):
        self.assertEqual(self.contract['increment'], '3.97')
        self.assertEqual(self.contract['base'], '95627fb7304730c373d3da315b0a49c25c5236fe')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['admissionOnly'])
        self.assertFalse(self.contract['i012MarkedComplete'])
        self.assertEqual(self.by['I-012']['status'], 'partial')
        self.assertFalse(self.by['I-012']['fullTaskComplete'])
        self.assertEqual(
            hashlib.sha256(self.by['I-012']['remainingAcceptance'].encode()).hexdigest(),
            '0fe5ba82eed38503c1094ab7835657c17fff42e3b6d635228d165322c7a4da6f',
        )
        self.assertEqual(
            hashlib.sha256(self.by['I-005']['remainingAcceptance'].encode()).hexdigest(),
            '020aac0478a449aee3edbd844c804b66ed04b5590dda87e711a957bd47295177',
        )
        self.assertEqual(self.by['I-006']['remainingAcceptance'], '')
        self.assertEqual(self.by['I-007']['remainingAcceptance'], '')
        self.assertEqual(
            hashlib.sha256(self.by['I-008']['remainingAcceptance'].encode()).hexdigest(),
            '892be4519be9822998032edca43842cef823bf0247068c7558c211b78e821cf8',
        )
        self.assertIn('Increment 3.97', self.by['I-012']['implementedScope'])
        self.assertIn('Increment 3.97', self.by['I-012']['remainingScope'])
        self.assertIn('class SaveAsCopyAdmission', self.src)
        self.assertIn('SAVE_AS_COPY_REQUIRES_NEW_PROJECT_ID', self.src)
        self.assertIn('SAVE_AS_BINDING_SWITCH_REQUIRED', self.src)
        self.assertIn('SAVE_AS_RELOCATE_KEEPS_PROJECT_ID', self.src)
        self.assertIn('SAVE_AS_COPY_KIND_UNKNOWN', self.src)
        self.assertIn('新工程副本', self.plan)
        self.assertIn('fork a new projectId', self.plan)
        self.assertIn('explicit binding switch', self.plan)
        self.assertIn('命名版本不复制大媒体', self.plan)
        self.assertTrue(self.contract['saveAsCopyForksNewProjectId'])
        self.assertTrue(self.contract['saveAsRelocateKeepsIdWithExplicitBindingSwitch'])
        self.assertTrue(self.contract['namedVersionMediaRecopyRemains311'])
        self.assertFalse(self.contract['namedVersionMediaRecopyRequalified'])
        self.assertFalse(self.contract['saveAsNamedVersionRequalified'])
        self.assertFalse(self.contract['explicitSaveRequalified'])
        self.assertFalse(self.contract['checkpointIdentityRequalified'])
        self.assertFalse(self.contract['forkNewProjectIdRequalified'])
        self.assertFalse(self.contract['storagePortRuntimeInvented'])
        self.assertFalse(self.contract['i014RestoreInvented'])
        self.assertFalse(self.contract['flutterWidgetTreeInvented'])
        self.assertEqual(self.contract['inversePatchKind'], 'restoreSnapshot')
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To394'])
        self.assertTrue(self.contract['i012RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['i005RemainingAcceptanceUnchanged'])
        self.assertEqual(self.by['I-025']['remainingAcceptance'], '恢复最后durable编辑；导出通过I-024。')
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-005', 'I-006', 'I-007', 'I-008', 'I-012', 'I-025', 'I-026', 'I-038'):
            self.assertEqual(self.by[tid]['status'], 'partial', tid)
            self.assertFalse(self.by[tid]['fullTaskComplete'], tid)
        for tid in ('I-035', 'I-055', 'I-059', 'I-060', 'I-061'):
            self.assertEqual(self.by[tid]['status'], 'planned', tid)
        self.assertFalse(self.contract['v006Passed'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_frozen_files_and_prior_contracts_stay(self):
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
