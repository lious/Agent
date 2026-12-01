"""4.96 original character / scene / prop expansion checks ONLY."""
import hashlib
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "docs/implementation/evidence/s10-prefab-character-scenes-v1"
PKG = ROOT / "packages/studio_prefab_assets"
ASSETS = PKG / "assets/prefab"
EDITOR = ROOT / "packages/studio_editor_ui"
SNAPSHOT = EV / "original-191-sha256.json"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class PrefabCharacterScenesTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / "contract.json").read_text())
        cls.status = json.loads((ROOT / "docs/implementation/task-status.json").read_text())
        cls.xd = json.loads((ROOT / "docs/implementation/multidevice-status.json").read_text())
        cls.adr = (ROOT / "docs/adr/0379-prefab-character-scenes.md").read_text()
        cls.plan = (ROOT / "docs/studio/spec/s10-prefab-character-scenes-v1.md").read_text()
        cls.manifest = json.loads((ASSETS / "manifest.json").read_text())
        cls.pubspec = json.loads((PKG / "pubspec.yaml").read_text())
        cls.catalog = json.loads((ASSETS / "looks/catalog.json").read_text())
        cls.by = {item["id"]: item for item in cls.status["tasks"]}
        cls.lib_sources = [path.read_text() for path in (PKG / "lib").rglob("*.dart")]
        cls.lib_sources.append((EDITOR / "lib/prefab_asset_library_panel.dart").read_text())
        cls.by_type = {}
        for asset in cls.manifest["assets"]:
            cls.by_type.setdefault(asset["type"], []).append(asset)
        cls.snapshot = json.loads(SNAPSHOT.read_text()) if SNAPSHOT.exists() else {}

    def test_increment_expands_cast_without_completing_gates_or_copying_brands(self):
        self.assertEqual(self.contract["increment"], "4.96")
        self.assertEqual(self.contract["adr"], "0379")
        self.assertTrue(self.contract["implementationSliceLanded"])
        self.assertEqual(self.status["counts"]["complete"], 0)
        self.assertEqual(self.status["counts"]["partial"], 62)
        self.assertEqual(self.status["counts"]["planned"], 12)
        self.assertEqual(self.status["counts"]["blocked"], 13)
        self.assertEqual(self.status["fullTasksCompleted"], 0)
        self.assertEqual(self.xd["counts"], {"complete": 0, "partial": 8, "planned": 1, "blocked": 1})
        self.assertEqual(self.by["I-055"]["status"], "planned")
        self.assertFalse(self.by["I-055"]["fullTaskComplete"])
        self.assertEqual(self.by["I-061"]["status"], "planned")
        self.assertEqual(self.by["I-025"]["remainingAcceptance"], "恢复最后durable编辑；导出通过I-024。")
        self.assertEqual(self.manifest["increment"], "4.93")
        self.assertEqual(self.manifest["adr"], "0376")
        self.assertEqual(self.manifest["castIncrement"], "4.96")
        self.assertEqual(self.manifest["castAdr"], "0379")
        self.assertFalse(self.manifest["thirdPartyCapture"])
        self.assertFalse(self.manifest["i061Claimed"])
        self.assertFalse(self.manifest["v026Claimed"])
        self.assertFalse(self.manifest["nerfOr3dgsOpened"])
        self.assertFalse(self.manifest["maskWipeOpened"])
        self.assertIn("CC0-1.0", self.adr)
        self.assertIn("original-procedural", self.plan)
        joined = "\n".join(self.lib_sources)
        for brand in ("CapCut", "Jianying", "剪映", "capcut"):
            self.assertNotIn(brand, joined)
            self.assertNotIn(brand, (ASSETS / "LICENSE").read_text())

    def test_character_scene_prop_counts_and_hashes(self):
        self.assertEqual(len(self.by_type["lookView"]), 4)
        self.assertEqual(len(self.by_type["characterLookView"]), 20)
        self.assertEqual(len(self.by_type["lookExpression"]), 24)
        self.assertEqual(len(self.by_type["characterLook"]), 5)
        self.assertEqual(len(self.by_type["lookCatalog"]), 1)
        self.assertEqual(len(self.by_type["playScene"]), 10)
        self.assertEqual(len(self.by_type["playProp"]), 16)
        self.assertEqual(len(self.catalog["looks"]), 6)
        self.assertEqual(
            [item["slug"] for item in self.catalog["looks"]],
            [
                "example-traveler",
                "mystery-detective",
                "urban-director",
                "ink-wanderer",
                "orbital-engineer",
                "campus-reporter",
            ],
        )
        flutter_assets = self.pubspec["flutter"]["assets"]
        seen = set()
        for asset in self.manifest["assets"]:
            path = ASSETS / asset["path"]
            self.assertTrue(path.is_file(), asset["path"])
            data = path.read_bytes()
            self.assertEqual(len(data), asset["bytes"], asset["path"])
            self.assertEqual(sha256(path), asset["sha256"], asset["path"])
            seen.add(asset["path"])
            declared = any(
                asset["path"] == rel.replace("assets/prefab/", "")
                or str(Path("assets/prefab") / asset["path"]).startswith(rel)
                or ("assets/prefab/" + asset["path"]).startswith(rel)
                for rel in flutter_assets
            )
            self.assertTrue(declared, f"{asset['path']} not declared in pubspec assets")
        self.assertGreaterEqual(len(self.manifest["assets"]), 191 + 148)
        self.assertTrue((ASSETS / "looks/catalog.json").is_file())
        self.assertTrue((ASSETS / "scenes/vintage-study.png").read_bytes().startswith(b"\x89PNG\r\n\x1a\n"))
        png = (ASSETS / "props/magnifier.png").read_bytes()
        self.assertTrue(png.startswith(b"\x89PNG\r\n\x1a\n"))
        self.assertEqual((int.from_bytes(png[16:20], "big"), int.from_bytes(png[20:24], "big")), (256, 256))

    def test_original_191_digests_are_unchanged(self):
        self.assertEqual(len(self.snapshot), 191)
        by_id = {asset["id"]: asset for asset in self.manifest["assets"]}
        for asset_id, old in self.snapshot.items():
            asset = by_id[asset_id]
            path = ASSETS / asset["path"]
            self.assertEqual(asset["path"], old["path"], asset_id)
            self.assertEqual(asset["sha256"], old["sha256"], asset_id)
            self.assertEqual(sha256(path), old["sha256"], asset_id)
            self.assertEqual(len(path.read_bytes()), old["bytes"], asset_id)

    def test_new_libraries_do_not_import_dart_io(self):
        pattern = re.compile(r"import\s+['\"]dart:io['\"]")
        for path in list((PKG / "lib").rglob("*.dart")) + [
            EDITOR / "lib/prefab_asset_library_panel.dart"
        ]:
            self.assertFalse(pattern.search(path.read_text()), path)

    def test_license_core_and_frozen_suites_were_not_rewritten(self):
        self.assertEqual(
            sha256(ROOT / "packages/studio_assets/third_party/sodium_web/LICENSE.core"),
            "508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683",
        )
        self.assertEqual(
            sha256(EDITOR / "test/foundation_app_test.dart"),
            "5f389e630c957d257e81773560201c8a35ce6e618215850055b01f1d75b4d06c",
        )
        self.assertEqual(
            sha256(
                EDITOR
                / "test/workbench/visual_language/i025_workbench_visual_language_test.dart"
            ),
            "0c4d63503f7fe6994411c72e0bac56f3588f919056664ed780e4a8c7845547aa",
        )
        self.assertEqual(
            sha256(EDITOR / "test/accessibility/i055_accessibility_actions_test.dart"),
            "89f0bd6a9d7e09437665c2f315394f7a2e1254d8f2e2f570416e8ffa59e79634",
        )
        self.assertEqual(self.contract["sqliteUserVersion"], 9)


if __name__ == "__main__":
    unittest.main()
