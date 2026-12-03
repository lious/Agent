"""Increment 4.97 product composition and persistence redlines."""
import hashlib
import json
from pathlib import Path
import subprocess
import unittest
ROOT = Path(__file__).resolve().parents[2]
BASE = '66a8c8ee0d4e1dd3afbc93463f80a833ffc4ee1a'
class CastScenesPersistenceTests(unittest.TestCase):
    def test_redlines(self):
        for path in [
            'docs/implementation/task-status.json', 'docs/implementation/multidevice-status.json',
            'packages/studio_editor_ui/lib/studio_workbench_inspector.dart',
            'packages/studio_editor_ui/lib/studio_workbench_models.dart',
            'packages/studio_editor_ui/lib/studio_workbench_monitor.dart',
            'packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart',
            'packages/studio_editor_ui/lib/workbench_motion_language.dart',
            'packages/studio_store/lib/studio_store.dart',
            'packages/studio_editor_ui/test/foundation_app_test.dart',
        ]:
            current = (ROOT/path).read_bytes()
            # This increment's five-file isolation is a historical boundary:
            # later approved art increments are explicitly allowed to edit them.
            if path.endswith(('studio_workbench_inspector.dart', 'studio_workbench_models.dart',
                              'studio_workbench_monitor.dart', 'workbench_editing_bay_theme.dart',
                              'workbench_motion_language.dart')):
                commits = subprocess.check_output(['git','rev-list','--reverse','--first-parent',f'{BASE}..HEAD'],cwd=ROOT,text=True).splitlines()
                if commits:
                    current = subprocess.check_output(['git','show',f'{commits[0]}:{path}'],cwd=ROOT)
            self.assertEqual(current,subprocess.check_output(['git','show',f'{BASE}:{path}'],cwd=ROOT))
        path=ROOT/'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),'508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683')
    def test_storage_and_web_safety(self):
        for rel in ['packages/studio_editor_ui/lib/creation_drafts_storage.dart',
                    'packages/studio_editor_ui/lib/mounted_cast_panel.dart',
                    'apps/studio_web/lib/creation_drafts_web_storage.dart']:
            self.assertNotIn("import 'dart:io'",(ROOT/rel).read_text())
        codec=(ROOT/'packages/studio_editor_ui/lib/creation_drafts_storage.dart').read_text()
        for key in ['CreationDraftsStorage','InMemoryDraftsStorage',"'schema': 1",'warning']:
            self.assertIn(key,codec)
    def test_cast_and_edit_commands(self):
        src=(ROOT/'packages/studio_editor_ui/lib/workbench_session.dart').read_text()
        for method in ['insertClip','extractSelected','splitAtPlayhead','deleteSelected','duplicateSelected',
                       'rateStretchSelected','trimSelected','setCharacterPose','toProjectJson','restoreProjectJson']:
            self.assertIn(method,src)
        wiring=(ROOT/'packages/studio_editor_ui/lib/prefab_shell_wiring.dart').read_text()
        for lane in ['looks','scenes','props']:
            self.assertIn(f'PrefabCatalogLane.{lane}',wiring)
    def test_asset_contract_untouched(self):
        path='packages/studio_prefab_assets/assets/prefab/manifest.json'
        actual=json.loads((ROOT/path).read_text())
        previous=json.loads(subprocess.check_output(['git','show',f'{BASE}:{path}'],cwd=ROOT))
        self.assertEqual(actual,previous)
        self.assertEqual(len(actual['assets']),339)
