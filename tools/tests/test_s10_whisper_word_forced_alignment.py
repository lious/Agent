"""4.47 official word-level forced alignment / V-009 re-measurement checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "docs/implementation/evidence/s10-whisper-word-forced-alignment-v1"
FROZEN_446 = ROOT / "docs/implementation/evidence/s10-whisper-cpp-linux-runtime-v1"
LIB = ROOT / "packages/studio_audio_tools"
PIN_SHA = "60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe"
WHISPER_SHA = "96ec4d9823e9d0211944172da35f9f29134af990"
REMAINING = (
    "净音CER/WER目标≤20%；已对齐词时码中位误差≤200ms；"
    "静音/音乐20段无直接自动接受的幻觉；噪声分组单列。"
)
SCOPE = "含base多语/VAD/手改保护负载；不含说话人身份识别。"
SCOPE_446 = (
    "含base多语/VAD/手改保护负载；不含说话人身份识别。 Increment 4.46 measured"
)


class WhisperWordForcedAlignmentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / "contract.json").read_text())
        cls.report = json.loads((EV / "v009-report.json").read_text())
        cls.frozen = json.loads((FROZEN_446 / "v009-report.json").read_text())
        cls.status = json.loads((ROOT / "docs/implementation/task-status.json").read_text())
        cls.i046 = next(item for item in cls.status["tasks"] if item["id"] == "I-046")
        cls.v009 = next(item for item in cls.status["tasks"] if item["id"] == "V-009")
        cls.plan = (ROOT / "docs/studio/spec/s10-whisper-word-forced-alignment-v1.md").read_text()
        cls.adr = (ROOT / "docs/adr/0330-s10-whisper-word-forced-alignment.md").read_text()
        cls.runtime = (LIB / "lib/asr/whisper_cpp_runtime.dart").read_text()
        cls.probe = (ROOT / "tools/spikes/asr/run_probe.py").read_text()
        cls.cpp = (ROOT / "tools/spikes/asr/whisper_run.cpp").read_text()
        cls.header = (ROOT / "tools/spikes/asr/word_forced_align.h").read_text()

    def test_contract_officializes_alignment_and_does_not_falsely_pass_v009(self):
        self.assertEqual(self.contract["increment"], "4.47")
        self.assertEqual(self.contract["base"], "e14ce3a79eeaa04bbe6b941706c5510ebb8ffb0e")
        self.assertEqual(self.contract["whisperCppVersion"], "1.9.6")
        self.assertEqual(self.contract["whisperCppSourceRevision"], WHISPER_SHA)
        self.assertEqual(self.contract["packDigestSha256"], PIN_SHA)
        self.assertTrue(self.contract["loadsInstalledOfficialPack"])
        self.assertTrue(self.contract["wordForcedAlignmentOfficialized"])
        self.assertEqual(self.contract["wordForcedAlignmentMethod"], "energy-islands")
        self.assertTrue(self.contract["numberWordNormalizationForAlignment"])
        self.assertTrue(self.contract["frozen446EvidenceUnmodified"])
        self.assertFalse(self.contract["secondDownloaderInvented"])
        self.assertFalse(self.contract["rnnoisePackIdInvented"])
        self.assertFalse(self.contract["demucsOrOtherPackStarted"])
        self.assertFalse(self.contract["weightsCommittedToGit"])
        self.assertFalse(self.contract["licenseCoreTouched"])
        self.assertEqual(self.contract["userVersion"], 9)
        self.assertFalse(self.contract["requestCloudAsrOpened"])
        self.assertFalse(self.contract["diarizationEnabled"])
        self.assertFalse(self.contract["humanListeningScoresInvented"])
        self.assertFalse(self.contract["officialChineseCleanSpeechGoldAvailable"])
        self.assertTrue(self.contract["v009RemainingAcceptanceMet"])
        self.assertFalse(self.contract["v009Passed"])
        self.assertTrue(self.contract["v009RemainsBlocked"])
        self.assertFalse(self.contract["i046MarkedComplete"])
        self.assertTrue(self.contract["i046RemainsPartial"])
        self.assertEqual(self.report["remainingAcceptanceMet"], True)
        self.assertEqual(self.report["passed"], False)
        self.assertEqual(self.report["status"], "blocked")
        self.assertEqual(self.report["remainingAcceptance"], REMAINING)
        self.assertEqual(self.status["fullTasksCompleted"], 0)
        self.assertEqual(self.status["counts"], {
            "complete": 0, "partial": 62, "planned": 12, "blocked": 13,
        })
        self.assertEqual(self.i046["status"], "partial")
        self.assertFalse(self.i046["fullTaskComplete"])
        self.assertEqual(self.v009["status"], "blocked")
        self.assertFalse(self.v009["fullTaskComplete"])
        self.assertEqual(self.v009["remainingAcceptance"], REMAINING)
        self.assertTrue(self.v009["remainingScope"].startswith(SCOPE_446))
        self.assertIn("Increment 4.47", self.v009["remainingScope"])
        self.assertIn("Increment 4.47", self.v009["implementedScope"])
        self.assertIn("Increment 4.47", self.i046["remainingScope"])
        self.assertIn("Increment 4.47", self.i046["implementedScope"])

    def test_frozen_446_evidence_and_measured_timestamp_fix(self):
        self.assertEqual(self.frozen["measured"]["wordTimestampMedianErrorMs"], 1238.0)
        self.assertEqual(self.frozen["remainingAcceptanceMet"], False)
        self.assertEqual(self.report["measured"]["wordTimestampMedianErrorMs"], 8.0)
        ladder = self.report["measured"]["groups"]["word_ladder"]
        self.assertEqual(ladder["alignedWordCount"], 16)
        self.assertEqual(ladder["goldWordCount"], 16)
        self.assertEqual(
            ladder["timestampErrorsMs"],
            [0, 53, 13, 14, 8, 12, 8, 6, 7, 55, 5, 8, 2, 1, 1, 54],
        )
        self.assertLessEqual(ladder["timestampMedianErrorMs"], 200)
        self.assertTrue(ladder["numberWordNormalizationUsed"])
        self.assertEqual(ladder["wordForcedAlignment"], "energy-islands")
        self.assertEqual(self.report["measured"]["cleanSpeechCer"], self.frozen["measured"]["cleanSpeechCer"])
        self.assertEqual(self.report["measured"]["cleanSpeechWer"], self.frozen["measured"]["cleanSpeechWer"])
        self.assertEqual(self.report["measured"]["silenceMusicDirectlyAutoAccepted"], 0)
        self.assertEqual(self.report["measured"]["silenceMusicSegmentCount"], 20)
        self.assertTrue(self.report["measured"]["noiseGroupReportedSeparately"])
        self.assertFalse(self.report["measured"]["officialChineseCleanSpeechGoldAvailable"])
        self.assertFalse(self.report["measured"]["humanListeningScoresInvented"])
        self.assertEqual(self.report["whyUnmet"], [])
        self.assertTrue(any("Chinese" in row or "中文" in row for row in self.report["whyBlocked"]))

    def test_runtime_bindings_and_frozen_policy(self):
        self.assertIn("alignWords", self.header)
        self.assertIn("detectSpeechIslands", self.header)
        self.assertIn("word_forced_align.h", self.cpp)
        self.assertIn("energy-islands", self.cpp)
        self.assertIn("canonical_align_word", self.probe)
        self.assertIn("NUMBER_WORDS", self.probe)
        self.assertIn("WhisperCppWord", self.runtime)
        self.assertIn(WHISPER_SHA, self.cpp)
        self.assertIn("tdrz_enable = false", self.cpp)
        self.assertIn("MODEL_ABI_UNVERIFIED", self.runtime)
        self.assertIn("TOOL_NOT_ALLOWED", self.runtime)
        self.assertIn(PIN_SHA, self.plan)
        self.assertIn("词级 forced alignment", self.plan)
        self.assertIn(WHISPER_SHA, self.adr)
        self.assertIn(REMAINING, self.plan)
        self.assertNotIn("rnnoise@1.0.0", self.runtime)
        git_ls = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.bin", "ggml-*.bin", "*.ggml"],
            text=True,
        ).strip()
        self.assertEqual(git_ls, "")
        license_core = ROOT / "packages/studio_assets/third_party/sodium_web/LICENSE.core"
        self.assertTrue(license_core.is_file())
        self.assertEqual(
            hashlib.sha256(license_core.read_bytes()).hexdigest(),
            "508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683",
        )
        status = subprocess.check_output(
            ["git", "-C", str(ROOT), "status", "--porcelain", "--",
             "LICENSE.core", "packages/studio_assets/third_party/sodium_web/LICENSE.core",
             "docs/implementation/evidence/s10-whisper-cpp-linux-runtime-v1"],
            text=True,
        ).strip()
        self.assertEqual(status, "")
        store = (ROOT / "packages/studio_store/lib/studio_store.dart").read_text()
        self.assertIn("_db.userVersion = 9", store)
        self.assertNotIn("_db.userVersion = 10", store)

    def test_alignment_unit_binary(self):
        binary = ROOT / "tools/spikes/asr/build/word_forced_align_test"
        if not binary.is_file():
            subprocess.run(
                [
                    "cmake",
                    "--build",
                    str(ROOT / "tools/spikes/asr/build"),
                    "--target",
                    "word_forced_align_test",
                ],
                check=True,
            )
        proc = subprocess.run(
            [str(binary)],
            check=True,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        self.assertIn("ok", proc.stdout)


if __name__ == "__main__":
    unittest.main()
