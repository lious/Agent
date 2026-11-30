"""3.86 Look / three-view DEV preview checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s8e-look-three-view-preview-v1'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class LookThreeViewPreviewTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s8e-look-three-view-preview-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0284-s8e-look-three-view-preview.md').read_text()
        cls.src = (ROOT / 'packages/studio_assets/lib/character/look_three_view_preview.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.by = {item['id']: item for item in cls.status['tasks']}

    def test_increment_lands_dev_preview_without_i004_or_schema_rewrite(self):
        self.assertEqual(self.contract['increment'], '3.86')
        self.assertEqual(self.contract['base'], '82c0dc7cd2c8764410ffc4cca02675c19bcffaff')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertEqual(self.by['I-036']['status'], 'partial')
        self.assertFalse(self.by['I-036']['fullTaskComplete'])
        self.assertIn('Increment 3.86', self.by['I-036']['implementedScope'])
        self.assertIn('Increment 3.86', self.by['I-036']['remainingScope'])
        self.assertIn('class LookThreeViewPreviewApi', self.src)
        self.assertIn('threeViewRoles', self.src)
        self.assertIn('LOOK_VIEW_MISSING', self.src)
        self.assertIn('SYNTHETIC_PRESENTED_AS_CAPTURE', self.src)
        self.assertIn('SYNTHETIC_FILL_UNAPPROVED', self.src)
        self.assertIn('ORIGINAL_REFERENCE_OVERWRITE_FORBIDDEN', self.src)
        self.assertIn('I004_ASSET_ATTACH_UNOPENED', self.src)
        self.assertIn('EXACT_3D_RECONSTRUCTION_UNSUPPORTED', self.src)
        self.assertIn('IDENTITY_PIXEL_LOCK_UNSUPPORTED', self.src)
        self.assertIn('widgetTreeInvented', self.src)
        self.assertIn('缺侧面可标缺', self.plan)
        self.assertIn('不合成后冒充真实采集', self.plan_flat)
        self.assertIn('I-004', self.plan)
        self.assertFalse(self.contract['i004AssetAttachOpened'])
        self.assertFalse(self.contract['characterPackSchemaRewritten'])
        self.assertFalse(self.contract['missingSidePresentedAsRealCapture'])
        self.assertFalse(self.contract['exact3dReconstructionClaimed'])
        self.assertFalse(self.contract['identityPixelLockClaimed'])
        self.assertFalse(self.contract['widgetTreeInvented'])
        self.assertFalse(self.contract['semanticTreeWidgetInvented'])
        self.assertFalse(self.contract['foundationAppRewritten'])
        self.assertFalse(self.contract['roleCardSurfaceInvented'])
        self.assertFalse(self.contract['projectDocumentMutated'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To385'])
        self.assertEqual(self.by['I-037']['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.by['I-037']['remainingScope'])
        for tid in ('I-035', 'I-055', 'I-059', 'I-061'):
            self.assertEqual(self.by[tid]['status'], 'planned', tid)
            self.assertFalse(self.by[tid]['fullTaskComplete'], tid)
        self.assertFalse(self.contract['v006Passed'])
        self.assertFalse(self.contract['v020Passed'])
        self.assertFalse(self.contract['v026Passed'])
        self.assertFalse(self.contract['productionFtsRagClaimed'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })

    def test_frozen_files_and_prior_contracts_stay(self):
        for path in I036:
            text = path.read_text()
            self.assertIn('fts5Enabled', text)
            self.assertIn('isFalse', text)
        for rel, digest in self.contract['unchangedFiles'].items():
            self.assertEqual(sha256(ROOT / rel), digest, rel)


if __name__ == '__main__':
    unittest.main()
