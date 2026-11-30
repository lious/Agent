"""3.81 I-035 DEV QA repair loop checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-i035-qa-repair-loop-v1'
V020 = ROOT / 'packages/studio_quality/test/quality/repair_graph/v020_qa_baseline_test.dart'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class I035QaRepairLoopTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s10-i035-qa-repair-loop-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0279-s10-i035-qa-repair-loop.md').read_text()
        cls.qa = (ROOT / 'packages/studio_quality/lib/qa.dart').read_text()
        cls.repair = (ROOT / 'packages/studio_quality/lib/repair.dart').read_text()
        cls.v020 = V020.read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.i035 = next(item for item in cls.status['tasks'] if item['id'] == 'I-035')
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')
        cls.v020_task = next(item for item in cls.status['tasks'] if item['id'] == 'V-020')

    def test_increment_lands_dev_loop_without_passing_v020(self):
        self.assertEqual(self.contract['increment'], '3.81')
        self.assertEqual(self.contract['base'], 'd411227db35a77a0c4eef7a8b297f0647c74864d')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertEqual(self.i035['status'], 'planned')
        self.assertFalse(self.i035['fullTaskComplete'])
        self.assertIn('Increment 3.81', self.i035['implementedScope'] + self.i035['remainingScope'])
        self.assertIn('class QaService', self.qa)
        self.assertIn('class RepairPlanner', self.repair)
        self.assertIn('class ReviewSession', self.repair)
        self.assertIn('passedShotsPaidRegenerated', self.repair)
        self.assertIn('lowConfidenceAutoPass', self.repair)
        self.assertIn('llmSelfScoreLoop', self.repair)
        self.assertIn('Gate V-020=qa remains unmet', self.plan_flat)
        self.assertIn('I-035 stays planned', self.plan_flat)
        self.assertFalse(self.contract['v020QaGateMet'])
        self.assertFalse(self.contract['v020Passed'])
        self.assertFalse(self.contract['precisionRecallClaimed'])
        self.assertFalse(self.contract['paidGenerationStarted'])
        self.assertFalse(self.contract['frozenV020SuiteRewritten'])
        self.assertIn('does not invent DependencyIndex or a', self.v020)
        self.assertIn('product QAService', self.v020)
        self.assertEqual(self.v020_task['status'], 'partial')
        self.assertFalse(self.v020_task['fullTaskComplete'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To380'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        for task_id in ('I-030', 'I-037', 'I-042', 'I-043', 'I-044', 'I-045', 'I-047', 'I-048', 'I-049', 'I-050'):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertEqual(item['status'], 'partial', task_id)
            self.assertFalse(item['fullTaskComplete'], task_id)
        for task_id in (
            'V-008', 'V-009', 'V-010', 'V-011', 'V-012', 'V-013', 'V-014',
            'V-015', 'V-016', 'V-017', 'V-018', 'V-019', 'V-020', 'V-021', 'V-022',
        ):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertIn(item['status'], ('blocked', 'planned', 'partial'), task_id)
            self.assertFalse(item['fullTaskComplete'], task_id)

    def test_frozen_files_and_prior_contracts_stay(self):
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
