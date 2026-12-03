"""Increment 5.00 / ADR 0383: planning integrity, not feature qualification."""
import hashlib
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
PLAN = ROOT / "docs/studio/plan/pro-nle-capability-alignment-v1.md"
ADR = ROOT / "docs/adr/0383-pro-nle-capability-alignment.md"
# Captured from clean baseline 8915f73bad9fd930b811251de4ca42c158e7521f.
FROZEN = {
    "docs/implementation/task-status.json":
        "5a3caccd508f1784e097fe20744fcfc28e5cd01a7d5a20294a3433bfb93ae545",
    "docs/implementation/multidevice-status.json":
        "7245d9b5431cd5041369bd91df581cae11235bead8f4639df9b5ff85dd75dd13",
    "packages/studio_assets/third_party/sodium_web/LICENSE.core":
        "508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683",
    "packages/studio_store/lib/studio_store.dart":
        "ef14a0b4b2310d7f04ffaa17e384a73696cb1d769d717f51c3ba66b8ed912367",
}


class ProNleCapabilityAlignment(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.plan = PLAN.read_text()
        cls.adr = ADR.read_text()
        cls.rows = re.findall(r"^\| (P-\d{3}) \| (.+) \|$", cls.plan, re.M)

    def test_eight_domains_have_four_unique_gaps_each(self):
        domains = re.findall(r"^### D(\d) · (.+)$", self.plan, re.M)
        self.assertEqual([x[0] for x in domains], list("12345678"))
        for (_, title), keyword in zip(domains, (
                "媒体导入", "时间线", "关键帧", "调色", "音频", "字幕", "工程互通", "多端")):
            self.assertIn(keyword, title)
        self.assertEqual([x[0] for x in self.rows],
                         [f"P-{n:03}" for n in range(1, 33)])
        self.assertEqual(len(set(x[0] for x in self.rows)), 32)
        blocks = re.split(r"^### D\d · .+$", self.plan, flags=re.M)[1:]
        for block in blocks:
            self.assertEqual(len(re.findall(r"^\| P-\d{3} \|", block, re.M)), 4)
        mentions = set(re.findall(r"\bP-\d{3}\b", self.plan))
        self.assertEqual(mentions, set(x[0] for x in self.rows))

    def test_every_gap_has_state_crosswalk_target_and_acceptance(self):
        old = json.loads((ROOT / "docs/implementation/task-status.json").read_text())
        xd = json.loads((ROOT / "docs/implementation/multidevice-status.json").read_text())
        known = {x["id"] for x in old["tasks"] + xd["tasks"]}
        targets = set()
        for gap, row in self.rows:
            cells = row.split(" | ")
            self.assertEqual(len(cells), 4, gap)
            title, current, crosswalk, acceptance = cells
            self.assertTrue(title, gap)
            self.assertRegex(current, r"^[ABCD](?:\+[ABCD])*：", gap)
            self.assertGreater(len(current), 20, gap)
            ids = re.findall(r"\b(?:I|V)-\d{3}\b|\bXD-\d{3}\b", crosswalk)
            self.assertTrue(ids, gap)
            self.assertTrue(set(ids) <= known, (gap, ids))
            self.assertRegex(acceptance, r"^5\.(?:0[1-9]|1[0-2])：", gap)
            self.assertGreater(len(acceptance), 30, gap)
            targets.update(re.findall(r"5\.\d{2}", acceptance))
        self.assertEqual(targets, {f"5.{n:02}" for n in range(1, 13)})

    def test_six_phases_have_platform_tests_and_honesty_gates(self):
        phases = re.findall(r"^\| Phase (5[A-F]) \| (.+) \|$", self.plan, re.M)
        self.assertEqual([x[0] for x in phases], [f"5{x}" for x in "ABCDEF"])
        for index, (_, row) in enumerate(phases):
            cells = row.split(" | ")
            self.assertEqual(len(cells), 4)
            self.assertIn(f"5.{index * 2 + 1:02}", cells[0])
            self.assertIn(f"5.{index * 2 + 2:02}", cells[0])
            for cell in cells:
                self.assertGreater(len(cell), 25)
        for token in ("真实抽帧", "PCM", "Proxy", "Relink", "Linux", "Web",
                      "dart:io", "widget", "真机", "许可", "未生成 PCM 波形"):
            self.assertIn(token, self.plan)

    def test_primary_sources_and_local_links_resolve(self):
        for source in ("../spec/FULL-SPEC.md", "../tasks/work-items.md",
                       "../../addenda/multidevice-v1.md",
                       "../../addenda/workbench-visual-language-12d.md"):
            self.assertIn(source, self.plan)
        for document, text in ((PLAN, self.plan), (ADR, self.adr)):
            for target in re.findall(r"\]\(([^)#]+)(?:#[^)]*)?\)", text):
                if "://" not in target:
                    self.assertTrue((document.parent / target).is_file(), target)

    def test_adr_is_planning_not_a_completion_claim(self):
        for text in (self.plan, self.adr):
            for token in ("5.00", "0383", "0/62/12/13", "0/8/1/1"):
                self.assertIn(token, text)
        for token in ("Phase 5A", "5.01", "5.02", "尚未实施", "代理", "PCM"):
            self.assertIn(token, self.adr)
        self.assertIn("本次未重跑 Flutter/native/真机资格测试", self.plan)

    def test_frozen_bytes_including_remaining_acceptance_unchanged(self):
        for name, digest in FROZEN.items():
            self.assertEqual(hashlib.sha256((ROOT / name).read_bytes()).hexdigest(),
                             digest, name)

    def test_frozen_counts_and_sqlite_version(self):
        original = json.loads((ROOT / "docs/implementation/task-status.json").read_text())
        xd = json.loads((ROOT / "docs/implementation/multidevice-status.json").read_text())
        self.assertEqual(len(original["tasks"]), 87)
        self.assertEqual(len(xd["tasks"]), 10)
        for data, values in ((original, [0, 62, 12, 13]), (xd, [0, 8, 1, 1])):
            expected = dict(zip(("complete", "partial", "planned", "blocked"), values))
            self.assertEqual(data["counts"], expected)
            self.assertEqual({key: sum(t["status"] == key for t in data["tasks"])
                              for key in expected}, expected)
        source = (ROOT / "packages/studio_store/lib/studio_store.dart").read_text()
        versions = [int(x) for x in re.findall(r"_db\.userVersion\s*=\s*(\d+)", source)]
        self.assertEqual(max(versions), 9)


if __name__ == "__main__":
    unittest.main()
