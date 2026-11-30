"""4.14 I-013 known-restriction disclosure admission checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/i013-restriction-disclosure'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class RestrictionDisclosureAdmissionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s1a-restriction-disclosure-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0298-s1a-restriction-disclosure.md').read_text()
        cls.src = (ROOT / 'packages/studio_restriction_disclosure_probe/lib/restriction_disclosure_admission.dart').read_text()
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_admission_without_opening_runtimes(self):
        self.assertEqual(self.contract['increment'], '4.14')
        self.assertEqual(self.contract['base'], 'b6aaca8b22bf73413bd06a2785e972fc653be311')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['admissionOnly'])
        self.assertFalse(self.contract['i013MarkedComplete'])
        self.assertFalse(self.contract['fabricatedGrantOfficialized'])
        self.assertFalse(self.contract['i033GrantRequalified'])
        self.assertFalse(self.contract['paidApiCalled'])
        self.assertEqual(self.by['I-013']['status'], 'partial')
        self.assertFalse(self.by['I-013']['fullTaskComplete'])
        self.assertIn('运行job归档固定rev并报告pending', self.by['I-013']['remainingAcceptance'])
        self.assertEqual(
            self.by['I-001']['remainingAcceptance'],
            'flutter analyze/dart test零错误；两App同asset字节但session不可互读；runner未知任务非零退出。',
        )
        self.assertIn('namespace越界读写=0', self.by['I-003']['remainingAcceptance'])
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

    def test_codes_and_plan_bind_the_s1a_disclosure_leftover(self):
        for token in (
            'KNOWN_RESTRICTION_DISCLOSURE_KIND_UNKNOWN',
            'NONCOMMERCIAL_RESTRICTION_MUST_BE_DISCLOSED',
            'TERRITORY_RESTRICTION_MUST_BE_DISCLOSED',
            'REVENUE_RESTRICTION_MUST_BE_DISCLOSED',
            'COMPETITION_RESTRICTION_MUST_BE_DISCLOSED',
            'RestrictionDisclosureAdmission',
        ):
            self.assertIn(token, self.src)
        self.assertIn('已知非商用、地域、营收、竞争限制如实展示', self.plan)
        self.assertIn('不伪造grant', self.plan)
        self.assertIn('RestrictionDisclosureAdmission', self.adr)
        self.assertIn('assessModelPackLicense', self.plan)
        self.assertIn('s1a-restriction-disclosure-v1.md', (ROOT / 'docs/studio/spec/s1a.md').read_text())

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
