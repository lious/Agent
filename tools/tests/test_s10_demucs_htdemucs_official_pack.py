"""4.48 official demucs-htdemucs@1.0.0 pin/install checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-demucs-htdemucs-official-pack-v1'
LIB = ROOT / 'packages/studio_model_install'
PIN_SHA = '8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4'
PIN_URL = (
    'https://dl.fbaipublicfiles.com/demucs/hybrid_transformer/'
    '955717e8-8726e21a.th'
)
LICENSE_SHA = 'cf9b17822d1fcd4ff32ccbe14183386fb3adf6f2ff92dc184130823f7fc28173'
V010_RA = (
    '已知混音SI-SDR改善目标≥3dB；输出无NaN/clip；'
    '含residual重建相对RMS误差≤1e-5；10段语音主观中位≥3.5/5。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class DemucsHtdemucsOfficialPackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.pin = json.loads((EV / 'official-pin.json').read_text())
        cls.report = json.loads((EV / 'install-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i047 = next(item for item in cls.status['tasks'] if item['id'] == 'I-047')
        cls.v010 = next(item for item in cls.status['tasks'] if item['id'] == 'V-010')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.i010 = next(item for item in cls.status['tasks'] if item['id'] == 'I-010')
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-demucs-htdemucs-official-pack-pin-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0331-s10-demucs-htdemucs-official-pack-pin.md'
        ).read_text()

    def test_contract_pins_official_artifact_and_does_not_claim_v010(self):
        self.assertEqual(self.contract['increment'], '4.48')
        self.assertEqual(
            self.contract['base'],
            '44b481a6fbbf7ecd9f47efd98b4168e25d00b43a',
        )
        self.assertEqual(self.contract['officialUrl'], PIN_URL)
        self.assertEqual(self.contract['filename'], '955717e8-8726e21a.th')
        self.assertEqual(self.contract['sizeBytes'], 84141911)
        self.assertEqual(self.contract['digestSha256'], PIN_SHA)
        self.assertEqual(
            self.contract['sourceRevision'],
            'ef66d254cd6d558e207eeff2c4b8d053db2e77dd',
        )
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertTrue(self.contract['productionVerifyIsUpstreamDigest'])
        self.assertFalse(self.contract['studioPublisherRootInvented'])
        self.assertFalse(self.contract['studioSignatureForged'])
        self.assertFalse(self.contract['grantRefMinted'])
        self.assertFalse(self.contract['packMarkedAlreadyLicensed'])
        self.assertEqual(self.contract['licenseStatus'], 'unknown')
        self.assertTrue(self.contract['allowWithWarning'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['htdemucsFtBagUsed'])
        self.assertFalse(self.contract['unofficialQuantizationUsed'])
        self.assertFalse(self.contract['whisperPackUninstalledInThisSlice'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertFalse(self.contract['v010Passed'])
        self.assertFalse(self.contract['v010RemainingAcceptanceMet'])
        self.assertFalse(self.contract['subjectiveMedianInvented'])
        self.assertTrue(self.contract['i047RemainsPartial'])
        self.assertTrue(self.contract['v010RemainsBlocked'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.i047['status'], 'partial')
        self.assertFalse(self.i047['fullTaskComplete'])
        self.assertEqual(self.v010['status'], 'blocked')
        self.assertFalse(self.v010['fullTaskComplete'])
        self.assertEqual(self.v010['remainingAcceptance'], V010_RA)
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_pin_and_license_evidence_match_recorded_files(self):
        self.assertEqual(self.pin['payloadUrl'], PIN_URL)
        self.assertEqual(self.pin['digestSha256'], PIN_SHA)
        self.assertEqual(self.pin['license']['status'], 'unknown')
        self.assertIsNone(self.pin['license']['grantRef'])
        self.assertEqual(self.pin['license']['project']['termsSha256'], LICENSE_SHA)
        self.assertEqual(sha256(EV / 'facebookresearch-demucs.LICENSE'), LICENSE_SHA)
        self.assertIn(PIN_URL, self.pins)
        self.assertIn(PIN_SHA, self.pins)
        self.assertIn('84141911', self.pins)
        self.assertIn('955717e8-8726e21a.th', self.pins)
        self.assertIn('torch-th', self.pins)
        self.assertIn('upstreamDigest', self.pins)
        self.assertIn('packDemucsHtdemucs', self.pins)
        self.assertNotIn('rnnoise@1.0.0', self.pins)
        self.assertIn(PIN_URL, self.plan)
        self.assertIn(PIN_SHA, self.adr)
        self.assertIn(V010_RA, self.plan)
        self.assertIn(V010_RA, self.adr)
        self.assertFalse(self.report['studioSignatureMinted'])
        self.assertFalse(self.report['v010RemainingAcceptanceMet'])
        self.assertEqual(self.report['digestSha256Measured'], PIN_SHA)
        self.assertTrue(self.report['digestMatchesPin'])
        self.assertEqual(self.report['licenseStatus'], 'unknown')
        self.assertIsNone(self.report['grantRef'])
        artifact = Path(self.report['artifactPath'])
        self.assertTrue(artifact.is_file())
        self.assertEqual(artifact.stat().st_size, 84141911)
        self.assertEqual(sha256(artifact), PIN_SHA)
        whisper = Path(
            '/workspace/studio-model-packs/whisper-base@1.0.0/'
            'versions/1.0.0/ggml-base.bin'
        )
        self.assertTrue(whisper.is_file())
        self.assertEqual(
            sha256(whisper),
            '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe',
        )


if __name__ == '__main__':
    unittest.main()
