"""3.94 I-005 selection and drag display-only checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s3-selection-drag-display-v1'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class SelectionDragDisplayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s3-selection-drag-display-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0291-s3-selection-drag-display.md').read_text()
        cls.src = (ROOT / 'packages/studio_document/lib/selection_drag_display.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_display_only_without_opening_runtimes(self):
        self.assertEqual(self.contract['increment'], '3.94')
        self.assertEqual(self.contract['base'], '2023bcd4d0557641cd8f94462a1283b07ebe50f8')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['displayOnly'])
        self.assertFalse(self.contract['i005MarkedComplete'])
        self.assertEqual(self.by['I-005']['status'], 'partial')
        self.assertFalse(self.by['I-005']['fullTaskComplete'])
        self.assertEqual(
            hashlib.sha256(self.by['I-005']['remainingAcceptance'].encode()).hexdigest(),
            '020aac0478a449aee3edbd844c804b66ed04b5590dda87e711a957bd47295177',
        )
        self.assertEqual(self.by['I-006']['remainingAcceptance'], '')
        self.assertEqual(self.by['I-007']['remainingAcceptance'], '')
        self.assertIn('Increment 3.94', self.by['I-005']['implementedScope'])
        self.assertIn('Increment 3.94', self.by['I-005']['remainingScope'])
        self.assertEqual(
            hashlib.sha256(self.by['I-008']['remainingAcceptance'].encode()).hexdigest(),
            '892be4519be9822998032edca43842cef823bf0247068c7558c211b78e821cf8',
        )
        self.assertIn('class SelectionDragDisplay', self.src)
        self.assertIn('MOBILE_GESTURE_RUNTIME_NOT_OPENED', self.src)
        self.assertIn('PINCH_ZOOM_IS_NOT_EDIT', self.src)
        self.assertIn('SELECTION_VIEWPORT_ONLY', self.src)
        self.assertIn('POINTER_MOVE_IS_GHOST_ONLY', self.src)
        self.assertIn('ESCAPE_DOES_NOT_WRITE', self.src)
        self.assertIn('OS_CLIPBOARD_NOT_INVENTED', self.src)
        self.assertIn('AUTO_CLOSE_NOT_INVENTED', self.src)
        self.assertIn('只改Viewport', self.plan_flat.replace('只改 Viewport', '只改Viewport'))
        self.assertIn('双指缩放不编辑', self.plan)
        self.assertIn('长按进入多选', self.plan)
        self.assertIn('Escape不写', self.plan_flat.replace('Escape 不写', 'Escape不写'))
        self.assertIn('不伪造', self.plan)
        self.assertFalse(self.contract['mobileGestureRuntimeOpened'])
        self.assertFalse(self.contract['mobileGestureRuntimeInvented'])
        self.assertFalse(self.contract['longPressRuntimeOpened'])
        self.assertFalse(self.contract['pinchZoomRuntimeOpened'])
        self.assertFalse(self.contract['pinchZoomPresentedAsEdit'])
        self.assertFalse(self.contract['setSelectionWritesDocument'])
        self.assertFalse(self.contract['setSelectionForgesRevision'])
        self.assertFalse(self.contract['pointerMoveWritesDocument'])
        self.assertFalse(self.contract['escapeWrites'])
        self.assertFalse(self.contract['osClipboardInvented'])
        self.assertFalse(self.contract['autoCloseInvented'])
        self.assertFalse(self.contract['commandClampAdmissionRequalified'])
        self.assertFalse(self.contract['frozenS3SuiteRewritten'])
        self.assertFalse(self.contract['newInvertAlgebraInvented'])
        self.assertEqual(self.contract['inversePatchKind'], 'restoreSnapshot')
        self.assertFalse(self.contract['videoMutedOpenedOnSetTrackState'])
        self.assertFalse(self.contract['trimPlannerSurfaceAdded'])
        self.assertFalse(self.contract['i007RemappingRuntimeOpened'])
        self.assertFalse(self.contract['p2Implemented'])
        self.assertFalse(self.contract['lumaWipeRuntimeOpened'])
        self.assertFalse(self.contract['i059Opened'])
        self.assertFalse(self.contract['i060Opened'])
        self.assertFalse(self.contract['trackEditAvailabilityDisplayReopened'])
        self.assertFalse(self.contract['widgetTreeInvented'])
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To392'])
        self.assertTrue(self.contract['doesNotRequalify302'])
        self.assertTrue(self.contract['i005RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['i006RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['i007RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['i008RemainingAcceptanceUnchanged'])
        self.assertEqual(self.by['I-025']['remainingAcceptance'], '恢复最后durable编辑；导出通过I-024。')
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-005', 'I-006', 'I-007', 'I-008', 'I-025', 'I-026', 'I-038'):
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
        self.assertFalse((ROOT / 'packages/studio_document/lib/trim_planner.dart').exists())

    def test_frozen_files_and_prior_contracts_stay(self):
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
