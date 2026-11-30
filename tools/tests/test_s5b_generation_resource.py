"""3.99 I-012 in-generation resource admission checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/i012-generation-resource'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class GenerationResourceAdmissionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s5b-generation-resource-v1.md').read_text()
        cls.src = (ROOT / 'packages/studio_generation_resource_probe/lib/generation_resource_admission.dart').read_text()
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_admission_without_opening_runtimes(self):
        self.assertEqual(self.contract['increment'], '3.99')
        self.assertEqual(self.contract['base'], 'b52769c1cecef5b02fcadaeabcdcaffacf96aea4')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['admissionOnly'])
        self.assertFalse(self.contract['i012MarkedComplete'])
        self.assertFalse(self.contract['i013MarkedComplete'])
        self.assertFalse(self.contract['i024MarkedComplete'])
        self.assertFalse(self.contract['i033MarkedComplete'])
        self.assertFalse(self.contract['i040MarkedComplete'])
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
        self.assertIn('Increment 3.99', self.by['I-012']['implementedScope'])
        self.assertIn('Increment 3.99', self.by['I-012']['remainingScope'])
        self.assertIn('class GenerationResourceAdmission', self.src)
        self.assertIn('GENERATION_MUST_NOT_MINT_REVISION', self.src)
        self.assertIn('WEIGHTS_RECOPY_FORBIDDEN', self.src)
        self.assertIn('CANDIDATE_NOT_READY_ASSET', self.src)
        self.assertIn('RESUME_TOKEN_FORBIDDEN', self.src)
        self.assertIn('PENDING_MEDIA', self.src)
        self.assertIn('UNFINISHED_SHOTS_UNDISCLOSED', self.src)
        self.assertIn('ATTACH_NOT_OPENED', self.src)
        self.assertIn('生成中的资源', self.plan)
        self.assertIn('PENDING_MEDIA', self.plan)
        self.assertIn('stateAtFreeze', self.plan)
        self.assertFalse(self.contract['i004AttachInvented'])
        self.assertFalse(self.contract['i013JobArchivalInvented'])
        self.assertFalse(self.contract['i013PackModeRequalified'])
        self.assertFalse(self.contract['s5cPendingMediaCompleteArchiveOfficialized'])
        self.assertFalse(self.contract['i040ProviderRequalified'])
        self.assertFalse(self.contract['i033Requalified'])
        self.assertFalse(self.contract['i024ExportRequalified'])
        self.assertFalse(self.contract['generationRuntimeOpened'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['saveAsCopyRequalified'])
        self.assertFalse(self.contract['adr0098Requalified'])
        self.assertEqual(self.contract['inversePatchKind'], 'restoreSnapshot')
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To397'])
        self.assertEqual(self.by['I-025']['remainingAcceptance'], '恢复最后durable编辑；导出通过I-024。')
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-005', 'I-006', 'I-007', 'I-008', 'I-012', 'I-013', 'I-024', 'I-025', 'I-026', 'I-033', 'I-038', 'I-040'):
            self.assertEqual(self.by[tid]['status'], 'partial', tid)
            self.assertFalse(self.by[tid]['fullTaskComplete'], tid)
        for tid in ('I-035', 'I-055', 'I-059', 'I-060', 'I-061'):
            self.assertEqual(self.by[tid]['status'], 'planned', tid)
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_frozen_files_and_prior_contracts_stay(self):
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
