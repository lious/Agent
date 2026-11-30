"""4.45 official whisper-base@1.0.0 pin/install checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-whisper-base-official-pack-v1'
LIB = ROOT / 'packages/studio_model_install'
PIN_SHA = '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe'
PIN_URL = 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin'
WEIGHTS_SHA = 'b5d65a59060e68c4ff940e1eddfa6f94b2d68fdf58ed7f4dd57721c997e35e9d'
CODE_SHA = '94f29bbed6a22c35b992c5c6ebf0e7c92f13b836b90f36f461c9cf2f0f1d010d'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class WhisperBaseOfficialPackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.pin = json.loads((EV / 'official-pin.json').read_text())
        cls.report = json.loads((EV / 'install-report.json').read_text())
        cls.status = json.loads((ROOT / 'docs/implementation/task-status.json').read_text())
        cls.i046 = next(item for item in cls.status['tasks'] if item['id'] == 'I-046')
        cls.v009 = next(item for item in cls.status['tasks'] if item['id'] == 'V-009')
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()
        cls.plan = (ROOT / 'docs/studio/spec/s10-whisper-base-official-pack-pin-v1.md').read_text()
        cls.adr = (ROOT / 'docs/adr/0328-s10-whisper-base-official-pack-pin.md').read_text()

    def test_contract_pins_official_artifact_and_does_not_claim_v009(self):
        self.assertEqual(self.contract['increment'], '4.45')
        self.assertEqual(self.contract['base'], '50f2eddc462d716a42f693d8deea96ff17cda058')
        self.assertEqual(self.contract['officialUrl'], PIN_URL)
        self.assertEqual(self.contract['filename'], 'ggml-base.bin')
        self.assertEqual(self.contract['sizeBytes'], 147951465)
        self.assertEqual(self.contract['digestSha256'], PIN_SHA)
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertTrue(self.contract['productionVerifyIsUpstreamDigest'])
        self.assertFalse(self.contract['studioPublisherRootInvented'])
        self.assertFalse(self.contract['studioSignatureForged'])
        self.assertFalse(self.contract['grantRefMinted'])
        self.assertFalse(self.contract['packMarkedAlreadyLicensed'])
        self.assertEqual(self.contract['licenseStatus'], 'unknown')
        self.assertTrue(self.contract['allowWithWarning'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['otherProductionPacksDownloaded'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertFalse(self.contract['requestCloudAsrOpened'])
        self.assertFalse(self.contract['whisperCppRuntimeOpened'])
        self.assertFalse(self.contract['v009Passed'])
        self.assertFalse(self.contract['v009RemainingAcceptanceMet'])
        self.assertTrue(self.contract['i046RemainsPartial'])
        self.assertTrue(self.contract['v009RemainsBlocked'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.i046['status'], 'partial')
        self.assertFalse(self.i046['fullTaskComplete'])
        self.assertEqual(self.v009['status'], 'blocked')
        self.assertFalse(self.v009['fullTaskComplete'])
        self.assertEqual(
            self.v009['remainingAcceptance'],
            '净音CER/WER目标≤20%；已对齐词时码中位误差≤200ms；静音/音乐20段无直接自动接受的幻觉；噪声分组单列。',
        )

    def test_pin_and_license_evidence_match_recorded_files(self):
        self.assertEqual(self.pin['payloadUrl'], PIN_URL)
        self.assertEqual(self.pin['digestSha256'], PIN_SHA)
        self.assertEqual(self.pin['license']['status'], 'unknown')
        self.assertIsNone(self.pin['license']['grantRef'])
        self.assertEqual(self.pin['license']['weights']['termsSha256'], WEIGHTS_SHA)
        self.assertEqual(self.pin['license']['code']['termsSha256'], CODE_SHA)
        self.assertEqual(sha256(EV / 'openai-whisper.LICENSE'), WEIGHTS_SHA)
        self.assertEqual(sha256(EV / 'whisper.cpp.LICENSE'), CODE_SHA)
        self.assertIn(PIN_URL, self.pins)
        self.assertIn(PIN_SHA, self.pins)
        self.assertIn('147951465', self.pins)
        self.assertIn('ggml-base.bin', self.pins)
        self.assertIn('upstreamDigest', self.pins)
        self.assertIn(PIN_URL, self.plan)
        self.assertIn(PIN_SHA, self.adr)
        self.assertNotIn('rnnoise@1.0.0', self.pins)
        self.assertNotIn('dart:io', (LIB / 'lib/src/installer.dart').read_text())
        self.assertFalse(self.report['studioSignatureMinted'])
        self.assertFalse(self.report['v009RemainingAcceptanceMet'])
        self.assertEqual(self.report['digestSha256Measured'], PIN_SHA)


if __name__ == '__main__':
    unittest.main()
