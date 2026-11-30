"""4.20 I-013 personal-revenue-obligation admission checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/i013-personal-revenue-obligation'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class PersonalRevenueObligationAdmissionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s1b-personal-revenue-obligation-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0304-s1b-personal-revenue-obligation.md').read_text()
        cls.src = (ROOT / 'packages/studio_personal_revenue_obligation_probe/lib/personal_revenue_obligation_admission.dart').read_text()
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_admission_without_opening_runtimes(self):
        self.assertEqual(self.contract['increment'], '4.20')
        self.assertEqual(self.contract['base'], 'eed655c7114b89f2bf8e225ca2ab50671d290856')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['admissionOnly'])
        self.assertFalse(self.contract['i013MarkedComplete'])
        self.assertFalse(self.contract['outputReverseAuthorizesWeightRunOfficialized'])
        self.assertFalse(self.contract['commercialUseContextInvented'])
        self.assertFalse(self.contract['affiliateRevenueAggregated'])
        self.assertFalse(self.contract['storeReleaseClaimed'])
        self.assertFalse(self.contract['paidApiCalled'])
        self.assertEqual(self.by['I-013']['status'], 'partial')
        self.assertFalse(self.by['I-013']['fullTaskComplete'])
        self.assertIn('运行job归档固定rev并报告pending', self.by['I-013']['remainingAcceptance'])
        self.assertEqual(
            self.by['I-001']['remainingAcceptance'],
            'flutter analyze/dart test零错误；两App同asset字节但session不可互读；runner未知任务非零退出。',
        )
        self.assertIn('namespace越界读写=0', self.by['I-003']['remainingAcceptance'])
        self.assertIn('恢复最后durable编辑；导出通过I-024', self.by['I-025']['remainingAcceptance'])
        self.assertEqual(
            hashlib.sha256(self.by['I-012']['remainingAcceptance'].encode()).hexdigest(),
            '0fe5ba82eed38503c1094ab7835657c17fff42e3b6d635228d165322c7a4da6f',
        )
        self.assertEqual(
            hashlib.sha256(self.by['I-005']['remainingAcceptance'].encode()).hexdigest(),
            '020aac0478a449aee3edbd844c804b66ed04b5590dda87e711a957bd47295177',
        )
        self.assertIn('真实资金对账仍未打开', self.by['I-033']['remainingScope'])
        self.assertIn('不代表许可grant', self.by['I-033']['remainingScope'])
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        self.assertFalse((self.by['I-006'].get('remainingAcceptance') or '').strip())
        self.assertFalse((self.by['I-007'].get('remainingAcceptance') or '').strip())

    def test_codes_and_plan_bind_the_s1b_personal_revenue_obligation_leftover(self):
        for token in (
            'PERSONAL_REVENUE_OBLIGATION_KIND_UNKNOWN',
            'LOW_PERSONAL_REVENUE_DOES_NOT_LIFT_TERRITORY',
            'LOW_PERSONAL_REVENUE_DOES_NOT_PROMISE_GLOBAL_DISTRIBUTION',
            'PersonalRevenueObligationAdmission',
        ):
            self.assertIn(token, self.src)
        self.assertIn('个人低营收不解除地域等义务', self.plan)
        self.assertIn('不能据此承诺全球C端发行', self.plan)
        self.assertIn('O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN', self.plan)
        self.assertIn('PersonalRevenueObligationAdmission', self.adr)
        self.assertIn(
            's1b-personal-revenue-obligation-v1.md',
            (ROOT / 'docs/studio/spec/s1b.md').read_text(),
        )

    def test_counts_and_frozen_admissions_unchanged(self):
        self.assertEqual(self.status['counts'], {
            'complete': 0,
            'partial': 62,
            'planned': 12,
            'blocked': 13,
        })
        for tid in (
            'I-001', 'I-003', 'I-004', 'I-005', 'I-011', 'I-012', 'I-013',
            'I-014', 'I-024', 'I-025', 'I-026', 'I-033', 'I-040', 'I-042',
            'I-053', 'I-054',
        ):
            self.assertEqual(self.by[tid]['status'], 'partial')
            self.assertFalse(self.by[tid]['fullTaskComplete'])
        for rel, digest in self.contract['unchangedSha256'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
