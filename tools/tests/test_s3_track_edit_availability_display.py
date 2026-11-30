"""3.92 I-006 video muted/solo and TrimPlanner display-only checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s3-track-edit-availability-display-v1'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class TrackEditAvailabilityDisplayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s3-track-edit-availability-display-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0290-s3-track-edit-availability-display.md').read_text()
        cls.src = (ROOT / 'packages/studio_document/lib/track_edit_availability_display.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_display_only_without_opening_runtimes(self):
        self.assertEqual(self.contract['increment'], '3.92')
        self.assertEqual(self.contract['base'], '03cd540cdb2f94c3de7e7a40c688128239f3f70f')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['displayOnly'])
        self.assertFalse(self.contract['i006MarkedComplete'])
        self.assertEqual(self.by['I-006']['status'], 'partial')
        self.assertFalse(self.by['I-006']['fullTaskComplete'])
        self.assertEqual(self.by['I-006']['remainingAcceptance'], '')
        self.assertEqual(self.by['I-007']['remainingAcceptance'], '')
        self.assertIn('Increment 3.92', self.by['I-006']['implementedScope'])
        self.assertIn('Increment 3.92', self.by['I-006']['remainingScope'])
        self.assertEqual(
            hashlib.sha256(self.by['I-008']['remainingAcceptance'].encode()).hexdigest(),
            '892be4519be9822998032edca43842cef823bf0247068c7558c211b78e821cf8',
        )
        self.assertIn('class TrackEditAvailabilityDisplay', self.src)
        self.assertIn('TRACK_VIDEO_MUTE_SOLO_NOT_OPENED', self.src)
        self.assertIn('TRIM_PLANNER_SURFACE_NOT_ADDED', self.src)
        self.assertIn('SYNC_MUST_NOT_BREAK_SILENTLY', self.src)
        self.assertIn('INVERT_ALGEBRA_NOT_INVENTED', self.src)
        self.assertIn('trim_planner.dart', self.src)
        self.assertFalse((ROOT / 'packages/studio_document/lib/trim_planner.dart').exists())
        self.assertIn('不静默破同步', self.plan_flat)
        self.assertIn('TrimPlanner', self.plan)
        self.assertFalse(self.contract['videoMutedOpenedOnSetTrackState'])
        self.assertFalse(self.contract['videoSoloOpenedOnSetTrackState'])
        self.assertFalse(self.contract['trimPlannerSurfaceAdded'])
        self.assertFalse(self.contract['trimPlannerRuntimeOpened'])
        self.assertFalse(self.contract['silentlyBreakingSyncAllowed'])
        self.assertFalse(self.contract['newInvertAlgebraInvented'])
        self.assertEqual(self.contract['inversePatchKind'], 'restoreSnapshot')
        self.assertFalse(self.contract['i007RemappingRuntimeOpened'])
        self.assertFalse(self.contract['p2Implemented'])
        self.assertFalse(self.contract['lumaWipeRuntimeOpened'])
        self.assertFalse(self.contract['i059Opened'])
        self.assertFalse(self.contract['i060Opened'])
        self.assertFalse(self.contract['speedMappingDisplayReopened'])
        self.assertFalse(self.contract['widgetTreeInvented'])
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To391'])
        self.assertTrue(self.contract['i006RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['i007RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['i008RemainingAcceptanceUnchanged'])
        self.assertEqual(self.by['I-025']['remainingAcceptance'], '恢复最后durable编辑；导出通过I-024。')
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-006', 'I-007', 'I-008', 'I-025', 'I-026', 'I-038'):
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
