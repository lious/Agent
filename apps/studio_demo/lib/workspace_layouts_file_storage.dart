import 'dart:io';
import 'dart:math';

import 'package:studio_editor_ui/studio_workbench_models.dart';

String _stripTrailingSeparators(String value) {
  return value.replaceFirst(RegExp(r'[/\\]+$'), '');
}

String? _nonEmptyEnv(Map<String, String> env, String key) {
  final raw = env[key]?.trim();
  if (raw == null || raw.isEmpty) return null;
  return _stripTrailingSeparators(raw);
}

/// Resolves the local desktop config path for named workspace layouts:
/// `<configBase>/studio/workspace_layouts.json`.
///
/// Priority:
/// 1. `STUDIO_CONFIG_DIR`
/// 2. Windows: `APPDATA` -> `USERPROFILE/AppData/Roaming` -> `fallbackRoot`
/// 3. macOS: `HOME/Library/Application Support` -> `fallbackRoot`
/// 4. Linux / other POSIX: `XDG_CONFIG_HOME` -> `HOME/.config` -> `fallbackRoot`
String resolveWorkspaceLayoutsFilePath({
  required String fallbackRoot,
  Map<String, String>? environment,
  bool? isMacOS,
  bool? isWindows,
}) {
  final env = environment ?? Platform.environment;
  final windows = isWindows ?? Platform.isWindows;
  final macOS = isMacOS ?? Platform.isMacOS;
  final cleanFallback = _stripTrailingSeparators(fallbackRoot.trim());

  String baseDir;
  final override = _nonEmptyEnv(env, 'STUDIO_CONFIG_DIR');
  if (override != null) {
    baseDir = override;
  } else if (windows) {
    final appData = _nonEmptyEnv(env, 'APPDATA');
    final userProfile = _nonEmptyEnv(env, 'USERPROFILE');
    if (appData != null) {
      baseDir = appData;
    } else if (userProfile != null) {
      baseDir = '$userProfile/AppData/Roaming';
    } else {
      baseDir = cleanFallback;
    }
  } else if (macOS) {
    final home = _nonEmptyEnv(env, 'HOME');
    baseDir = home != null ? '$home/Library/Application Support' : cleanFallback;
  } else {
    final xdg = _nonEmptyEnv(env, 'XDG_CONFIG_HOME');
    final home = _nonEmptyEnv(env, 'HOME');
    if (xdg != null) {
      baseDir = xdg;
    } else if (home != null) {
      baseDir = '$home/.config';
    } else {
      baseDir = cleanFallback;
    }
  }

  final cleanBase = _stripTrailingSeparators(baseDir);
  return '$cleanBase/studio/$kNativeWorkspaceLayoutsFileName';
}

/// Desktop-only synchronous file storage port for named workspace layouts.
/// Uses unique `.studio-layouts-*.pending` staging file + flush + atomic rename
/// and startup/pre-read orphan cleanup. Never writes `.bak` copies.
final class FileWorkspaceLayoutStoragePort
    implements WorkspaceLayoutStoragePort {
  FileWorkspaceLayoutStoragePort(this.path) {
    _cleanupOrphanedStaging();
  }

  final String path;
  static final Random _rng = Random.secure();

  File get _primary => File(path);

  @override
  WorkspaceLayoutStorageMode get storageMode =>
      WorkspaceLayoutStorageMode.nativeConfigFile;

  void _cleanupOrphanedStaging() {
    try {
      final parent = _primary.absolute.parent;
      if (!parent.existsSync()) return;
      for (final entity in parent.listSync(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isEmpty
            ? entity.path
            : entity.uri.pathSegments.last;
        if (name.startsWith('.studio-layouts-') && name.endsWith('.pending')) {
          try {
            entity.deleteSync();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  String _nextStagingPath() {
    final parent = _primary.absolute.parent.path;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final nonce = _rng.nextInt(1 << 30).toRadixString(16);
    return '$parent/.studio-layouts-$stamp-$nonce.pending';
  }

  @override
  String? readRawJson() {
    _cleanupOrphanedStaging();
    if (!_primary.existsSync()) return null;
    return _primary.readAsStringSync();
  }

  @override
  void writeRawJson(String jsonText) {
    _primary.parent.createSync(recursive: true);
    final pending = File(_nextStagingPath());
    try {
      pending.writeAsStringSync(jsonText, flush: true);
      pending.renameSync(_primary.path);
    } finally {
      if (pending.existsSync()) {
        try {
          pending.deleteSync();
        } catch (_) {}
      }
    }
  }
}
