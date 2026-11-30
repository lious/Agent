"""4.40 I-013 audit event-separation admission checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/i013-audit-event-separation'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class AuditEventSeparationAdmissionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s1c-audit-event-separation-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0324-s1c-audit-event-separation.md').read_text()
        cls.src = (
            ROOT / 'packages/studio_audit_event_separation_probe/lib/audit_event_separation_admission.dart'
        ).read_text()
        cls.by = {item['id']: item for item in cls.status['tasks']}
        cls.head_status = json.loads(
            subprocess.check_output(
                ['git', 'show', 'HEAD:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        cls.head_by = {item['id']: item for item in cls.head_status['tasks']}

    def test_increment_lands_admission_without_opening_runtimes(self):
        self.assertEqual(self.contract['increment'], '4.40')
        self.assertEqual(self.contract['base'], 'e02efedcd5b0c7fd8879f27189988cd220bdc8b9')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['admissionOnly'])
        self.assertFalse(self.contract['i013MarkedComplete'])
        self.assertFalse(self.contract['conversionPackageOfficialized'])
        self.assertFalse(self.contract['operationRecordingOfficialized'])
        self.assertFalse(self.contract['jobArchivalInvented'])
        self.assertFalse(self.contract['paidApiOfficialized'])
        self.assertFalse(self.contract['packingClusterReopened'])
        self.assertFalse(self.contract['typographyRuntimeInvented'])
        self.assertFalse(self.contract['schemaV10Merged'])
        self.assertFalse(self.contract['editProposalsInvented'])
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertFalse(self.contract['paidApiCalled'])
        self.assertFalse(self.contract['completeOpenTypeShapingClaimed'])
        self.assertEqual(self.by['I-013']['status'], 'partial')
        self.assertFalse(self.by['I-013']['fullTaskComplete'])
        self.assertIn('运行job归档固定rev并报告pending', self.by['I-013']['remainingAcceptance'])
        self.assertEqual(
            self.by['I-001']['remainingAcceptance'],
            'flutter analyze/dart test零错误；两App同asset字节但session不可互读；runner未知任务非零退出。',
        )
        self.assertIn('namespace越界读写=0', self.by['I-003']['remainingAcceptance'])
        self.assertEqual(
            self.by['I-025']['remainingAcceptance'],
            '恢复最后durable编辑；导出通过I-024。',
        )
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
        self.assertEqual(self.by['I-010']['status'], 'partial')
        self.assertFalse(self.by['I-010']['fullTaskComplete'])
        self.assertEqual(
            self.by['I-010']['remainingAcceptance'],
            self.head_by['I-010']['remainingAcceptance'],
        )
        self.assertTrue(
            self.by['I-010']['remainingAcceptance'].startswith(
                '源字幕区间裁切仍关闭；MP4/预览烧录仍拒绝；完整确定性字体fallback/shaping与任意ASS效果往返无损仍未宣称。'
            )
        )
        self.assertEqual(self.by['I-055']['status'], 'planned')
        self.assertFalse(self.by['I-055']['fullTaskComplete'])
        self.assertEqual(self.by['I-061']['status'], 'planned')
        self.assertFalse(self.by['I-061']['fullTaskComplete'])
        self.assertTrue(self.status['interpretation'].startswith('Increment 4.40'))
        self.assertIn('Increment 4.41', self.status['nextPriority'])
        self.assertNotIn('Increment 4.40:', self.status['nextPriority'][:40])
        self.assertIn('构建完整性仍固定sourceRevision', self.status['nextPriority'])

    def test_codes_and_plan_bind_the_s1c_audit_event_separation_leftover(self):
        for token in (
            'AUDIT_EVENT_SEPARATION_KIND_UNKNOWN',
            'AUDIT_EVENTS_MUST_REMAIN_SEPARATE',
            'AuditEventSeparationAdmission',
        ):
            self.assertIn(token, self.src)
        self.assertIn('分别记事件', self.plan)
        self.assertIn('第三方转换包另验', self.plan)
        self.assertIn('UPSTREAM_CONDITIONS_WASHED', self.plan)
        self.assertIn('AuditEventSeparationAdmission', self.adr)
        self.assertIn(
            's1c-audit-event-separation-v1.md',
            (ROOT / 'docs/studio/spec/s1c.md').read_text(),
        )

    def test_counts_and_frozen_admissions_unchanged(self):
        self.assertEqual(self.status['counts'], {
            'complete': 0,
            'partial': 62,
            'planned': 12,
            'blocked': 13,
        })
        for tid in (
            'I-001', 'I-003', 'I-004', 'I-005', 'I-010', 'I-011', 'I-012', 'I-013',
            'I-014', 'I-024', 'I-025', 'I-026', 'I-033', 'I-040', 'I-042',
            'I-053', 'I-054',
        ):
            self.assertEqual(self.by[tid]['status'], 'partial')
            self.assertFalse(self.by[tid]['fullTaskComplete'])
        for rel, digest in self.contract['unchangedSha256'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
