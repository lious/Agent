"""3.80 DEV run-model entrypoints for catalogued packs ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-dev-run-model-entrypoints-v1'
I036 = [
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_binding_test.dart',
    ROOT / 'packages/studio_assets/test/assets/character_versions/i036_character_pack_library_test.dart',
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class DevRunModelEntrypointTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.plan = (ROOT / 'docs/studio/spec/s10-dev-run-model-entrypoints-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0278-s10-dev-run-model-entrypoints.md').read_text()
        cls.erase = (ROOT / 'packages/studio_image_editor/lib/erase/erase_layer.dart').read_text()
        cls.track = (ROOT / 'packages/studio_video_tools/lib/tracking/mask_track.dart').read_text()
        cls.audio = (ROOT / 'packages/studio_audio_tools/lib/restore/audio_candidate.dart').read_text()
        cls.image = (ROOT / 'packages/studio_image_tools/lib/restore/restore_image_job.dart').read_text()
        cls.voice = (ROOT / 'packages/studio_voice/lib/advanced_voice.dart').read_text()
        cls.agent = (ROOT / 'packages/studio_agent/lib/edit_agent.dart').read_text()
        cls.ids = (ROOT / 'packages/studio_model_install/lib/src/pack_ids.dart').read_text()
        cls.plan_flat = ' '.join(cls.plan.replace('`', '').split())
        cls.i037 = next(item for item in cls.status['tasks'] if item['id'] == 'I-037')

    def test_increment_lands_dev_entrypoints(self):
        self.assertEqual(self.contract['increment'], '3.80')
        self.assertEqual(self.contract['base'], '9f860b35b7b5924d424d4969945ceac6ab6ab326')
        self.assertTrue(self.contract['implementationSliceLanded'])
        self.assertTrue(self.contract['officialAmendmentNotSilentRewrite'])
        self.assertIn('proposeSmartMask', self.erase)
        self.assertIn('packMobilesamVitT', self.erase)
        self.assertIn('proposeMatting', self.erase)
        self.assertIn('packBirefnetGeneral', self.erase)
        self.assertIn('propagateMemory', self.track)
        self.assertIn('packSam21HieraTiny', self.track)
        self.assertIn('previewDeepFilter', self.audio)
        self.assertIn('packDeepfilternet3', self.audio)
        self.assertIn('previewScunet', self.image)
        self.assertIn('packScunetColorRealPsnr', self.image)
        self.assertIn('class CosyVoice3Job', self.voice)
        self.assertIn('packCosyvoice30p5b2512', self.voice)
        self.assertIn('class OpenVoiceConversionJob', self.voice)
        self.assertIn('packOpenvoiceV2', self.voice)
        self.assertIn('class EditAgentSession', self.agent)
        self.assertIn('packQwen317b', self.agent)
        self.assertIn('RNNoise stays built-in', self.plan_flat)
        self.assertNotIn('rnnoise@', self.ids.lower())
        self.assertIn('createState()', self.audio)
        self.assertNotIn('packDeepfilternet3', self.audio.split('createState()')[1].split('previewDeepFilter')[0])
        self.assertIn('EnhanceReceipt preview()', self.image)
        self.assertNotIn('packScunetColorRealPsnr', self.image.split('EnhanceReceipt preview()')[1][:800])
        self.assertFalse(self.contract['forcedOntoExistingDefaultPaths'])
        self.assertFalse(self.contract['productionWeightsDownloaded'])
        self.assertFalse(self.contract['realInferenceRuntimeOpened'])
        self.assertFalse(self.contract['v008ToV013Passed'])
        self.assertFalse(self.contract['v014Passed'])
        self.assertFalse(self.contract['v015ToV018Passed'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['doesNotRequalify374To379'])
        self.assertEqual(self.i037['remainingAcceptance'], '')
        self.assertIn('签名包导入与 FTS 召回仍未打开', self.i037['remainingScope'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        for task_id in ('I-043', 'I-044', 'I-047', 'I-048', 'I-050', 'I-030'):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertEqual(item['status'], 'partial', task_id)
            self.assertFalse(item['fullTaskComplete'], task_id)
            self.assertIn('Increment 3.80', item['implementedScope'] + item['remainingScope'], task_id)
        for task_id in (
            'V-008', 'V-009', 'V-010', 'V-011', 'V-012', 'V-013', 'V-014',
            'V-015', 'V-016', 'V-017', 'V-018', 'V-019', 'V-021', 'V-022',
        ):
            item = next(task for task in self.status['tasks'] if task['id'] == task_id)
            self.assertIn(item['status'], ('blocked', 'planned'), task_id)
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
