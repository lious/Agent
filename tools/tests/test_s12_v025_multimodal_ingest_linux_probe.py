"""4.70 official Linux V-025 multimodal ingest probe checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s12-v025-multimodal-ingest-linux-probe-v1'
LIB = ROOT / 'packages/studio_context'
V025_RA = (
    '已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；'
    '同hash同参数付费解析≤1；删除后命中=0。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '12f2966f9c1d6d2ff1f0a074e807932e53a3538c'
WHISPER_REV = '96ec4d9823e9d0211944172da35f9f29134af990'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
    'I-043', 'V-011', 'V-008', 'I-030', 'I-041', 'V-016',
    'V-017', 'V-018', 'I-028', 'I-036',
)
I036_TESTS = (
    ROOT / 'packages/studio_assets/test/assets/character_versions/'
    'i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/'
    'i036_character_pack_library_test.dart',
)
I028_TEST = (
    ROOT / 'packages/studio_context/test/context/attachments/'
    'i028_ingest_projection_test.dart'
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class V025MultimodalIngestLinuxProbeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.report = json.loads((EV / 'probe-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.v025 = next(item for item in cls.status['tasks'] if item['id'] == 'V-025')
        cls.v017 = next(item for item in cls.status['tasks'] if item['id'] == 'V-017')
        cls.v018 = next(item for item in cls.status['tasks'] if item['id'] == 'V-018')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.plan = (
            ROOT / 'docs/studio/spec/s12-v025-multimodal-ingest-linux-probe-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0353-s12-v025-multimodal-ingest-linux-probe.md'
        ).read_text()
        cls.runtime = (LIB / 'lib/multimodal_ingest_linux.dart').read_text()
        cls.probe = (ROOT / 'tools/spikes/multimodal/run_probe.py').read_text()
        cls.reviews = (EV / 'reviews.md').read_text()

    def test_contract_pins_probe_and_does_not_falsely_pass_v025(self):
        self.assertEqual(self.contract['increment'], '4.70')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0353')
        self.assertEqual(self.contract['taskId'], 'V-025')
        self.assertEqual(
            self.contract['probePath'], 'tools/spikes/multimodal/run_probe.py'
        )
        self.assertEqual(self.contract['dartClass'], 'MultimodalIngestLinuxRunner')
        self.assertEqual(self.contract['dartPackage'], 'packages/studio_context')
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertFalse(self.contract['v025Passed'])
        self.assertFalse(self.contract['v025RemainingAcceptanceMet'])
        self.assertTrue(self.contract['v025RemainsPlanned'])
        self.assertTrue(self.contract['v025RemainingAcceptanceUnchanged'])
        self.assertFalse(self.contract['frozenTestsRewritten'])
        self.assertTrue(self.contract['i036Fts5AssertionsUntouched'])
        self.assertFalse(self.contract['vlVisualInferenceClaimed'])
        self.assertFalse(self.contract['fullMotionCoverageClaimed'])
        self.assertTrue(self.contract['constructedFixtureSmoke'])
        self.assertFalse(self.contract['weightsOrMediaFixturesCommitted'])
        self.assertFalse(self.contract['paidApiOpened'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.v025['status'], 'planned')
        self.assertFalse(self.v025['fullTaskComplete'])
        self.assertEqual(self.v025['remainingAcceptance'], V025_RA)
        self.assertEqual(self.v017['status'], 'blocked')
        self.assertEqual(self.v018['status'], 'blocked')
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_remaining_acceptance_stays_historically_unchanged(self):
        before = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
                text=True,
            )
        )
        prev = next(item for item in before['tasks'] if item['id'] == 'V-025')
        self.assertEqual(self.v025['remainingAcceptance'], prev['remainingAcceptance'])
        self.assertTrue(
            self.v025['implementedScope'].startswith(prev['implementedScope'])
        )
        self.assertTrue(
            self.v025['remainingScope'].startswith(prev['remainingScope'])
        )
        self.assertNotEqual(
            self.v025['implementedScope'], prev['implementedScope']
        )
        self.assertIn(
            'evidence/s12-v025-multimodal-ingest-linux-probe-v1/',
            self.v025['evidence'],
        )

    def test_untouched_task_remaining_fields_keep_4_69_text(self):
        before = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
                text=True,
            )
        )
        before_by = {item['id']: item for item in before['tasks']}
        after_by = {item['id']: item for item in self.status['tasks']}
        fields = (
            'remainingAcceptance',
            'remainingScope',
            'implementedScope',
            'status',
            'evidence',
            'blockers',
        )
        for task_id in UNTOUCHED:
            for field in fields:
                self.assertEqual(
                    after_by[task_id].get(field),
                    before_by[task_id].get(field),
                    f'{task_id}.{field} changed',
                )

    def test_probe_writes_only_the_report_path(self):
        self.assertIn('--report', self.probe)
        self.assertIn('Does not also write in-tree evidence', self.probe)
        self.assertIn('tools/spikes/multimodal/run_probe.py', self.plan)
        self.assertNotIn(
            'ROOT / "docs/implementation/evidence/s12-v025-multimodal-ingest-linux-probe-v1',
            self.probe,
        )
        self.assertNotIn('evidence.write_text', self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_a_pass(self):
        self.assertEqual(self.report['taskId'], 'V-025')
        self.assertTrue(self.report['constructedFixtureSmoke'])
        self.assertGreaterEqual(self.report['factAccuracy'], 0.95)
        self.assertEqual(self.report['factAccuracy'], 1.0)
        self.assertEqual(self.report['evidenceRefValidRate'], 1.0)
        self.assertLessEqual(self.report['sameHashSameParamsPaidParseCount'], 1)
        self.assertEqual(self.report['sameHashSameParamsPaidParseCount'], 0)
        self.assertEqual(self.report['sameHashSameParamsParseExecuteCount'], 1)
        self.assertEqual(self.report['postDeleteHitCount'], 0)
        self.assertEqual(self.report['networkRequestCount'], 0)
        self.assertEqual(self.report['paidApiSpendUsd'], 0)
        self.assertFalse(self.report['vlVisualInferenceClaimed'])
        self.assertEqual(self.report['vlLane'], 'unprovisioned')
        self.assertFalse(self.report['fullMotionCoverageClaimed'])
        self.assertTrue(self.report['sampledKeyframesDoNotClaimFullMotion'])
        self.assertFalse(self.report['v025RemainingAcceptanceMet'])
        self.assertEqual(self.report['v025RemainingAcceptance'], V025_RA)
        self.assertFalse(self.report['inTreeEvidenceWritten'])
        self.assertFalse(self.report['listeningMedianInvented'])
        self.assertIn('studio-whisper-run', self.report['tools']['whisperRunner'])
        self.assertEqual(self.report['tools']['whisperSourceRevision'], WHISPER_REV)
        self.assertIn('tesseract 5.5.0', self.report['tools']['tesseract'])
        self.assertIn('ffmpeg version 7.1.5', self.report['tools']['ffmpeg'])
        gold = set(self.report['goldFactIds'])
        self.assertEqual(
            gold,
            {'willow-1188', 'alpha-7259', 'harbor-3302', 'bridge-4401', 'north-gate'},
        )
        self.assertEqual(set(self.report['foundFactIds']), gold)
        refs = [fact['evidence'] for fact in self.report['facts']]
        self.assertTrue(all(
            ('page' in ev and ev['page'] >= 1)
            or ev.get('ptsMs', -1) >= 0
            or ev.get('bbox')
            for ev in refs
        ))
        lanes = {fact['lane'] for fact in self.report['facts']}
        self.assertEqual(lanes, {'text', 'pdf', 'ocr', 'asr'})
        self.assertGreaterEqual(self.report['keyframeCount'], 1)
        self.assertGreater(self.report['wallSeconds'], 0)

    def test_plan_adr_runtime_and_reviews_name_official_path(self):
        for text in (self.plan, self.adr, self.reviews, self.runtime, self.probe):
            self.assertIn('tools/spikes/multimodal/run_probe.py', text)
            self.assertIn(V025_RA, text)
        self.assertIn('MultimodalIngestLinuxRunner', self.runtime)
        self.assertIn('V025_GATE_UNMET', self.runtime)
        self.assertIn('fullMotionCoverageClaimed', self.runtime)
        self.assertIn('vlVisualInferenceClaimed', self.runtime)
        self.assertIn('sameHashSameParamsPaidParseCount', self.runtime)
        self.assertIn('studio-whisper-run', self.probe)
        self.assertIn('tesseract', self.probe)
        self.assertIn('pdftotext', self.probe)
        self.assertIn('pdftoppm', self.probe)
        self.assertIn('ffmpeg', self.probe)
        self.assertIn('不声称抽帧覆盖完整运动', self.plan)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        self.assertIn('v025RemainingAcceptanceMet is false', self.plan)
        self.assertIn('whisper-base@1.0.0', self.plan)

    def test_frozen_i028_i036_and_license_core_untouched(self):
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        for path in (*I036_TESTS, I028_TEST):
            rel = path.relative_to(ROOT).as_posix()
            before = subprocess.check_output(
                ['git', 'show', f'{BASE}:{rel}'], cwd=ROOT
            )
            self.assertEqual(path.read_bytes(), before, f'{rel} rewritten')
        binding = I036_TESTS[0].read_text()
        library = I036_TESTS[1].read_text()
        self.assertIn('expect(repoA.store.fts5Enabled, isFalse);', binding)
        self.assertIn('expect(store.fts5Enabled, isFalse);', library)
        self.assertIn('whisper-base@1.0.0', self.runtime)
        self.assertNotIn('rnnoise@1.0.0', self.runtime)
        self.assertNotIn('rnnoise@1.0.0', self.plan)
        self.assertNotIn('rnnoise@1.0.0', self.adr)


if __name__ == '__main__':
    unittest.main()
