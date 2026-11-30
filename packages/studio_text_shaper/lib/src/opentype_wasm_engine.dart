import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'opentype_engine_api.dart';
import 'opentype_wasm_codec.dart';

/// Web/WASM OpenType engine used from the Dart VM and official Linux
/// tests. It loads the same Emscripten wasm32 module a browser would
/// load, via a Node host. Shape results come from that module; this
/// class must not silently fall back to the Linux `.so` backend.
final class OpenTypeWasmEngine implements OpenTypeEngine {
  OpenTypeWasmEngine._({required this.moduleJsPath, required this.hostJsPath});

  final String moduleJsPath;
  final String hostJsPath;

  static OpenTypeWasmEngine? _instance;
  static int? _serverPort;
  static int? _serverPid;

  /// Recorded backend tag included in [NativeShapeResult.engineId].
  static const backendSuffix = 'wasm32';

  static bool get available {
    try {
      instance();
      return true;
    } on StudioException {
      return false;
    }
  }

  static OpenTypeWasmEngine instance() {
    if (_instance != null) return _instance!;
    final paths = resolveModulePaths();
    if (paths == null) {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
    }
    _instance = OpenTypeWasmEngine._(
      moduleJsPath: paths.$1,
      hostJsPath: paths.$2,
    );
    _instance!._ensureServer();
    return _instance!;
  }

  /// Build the wasm32 module if it is missing. Used by official tests.
  static String? ensureBuilt({String? repoRoot}) {
    final existing = resolveModulePaths(repoRoot: repoRoot);
    if (existing != null) return existing.$1;
    final root = repoRoot ?? _guessRepoRoot();
    if (root == null) return null;
    final script = File('$root/native/studio_text_shaper/wasm/build.sh');
    if (!script.existsSync()) return null;
    final proc = Process.runSync('sh', [
      script.path,
    ], workingDirectory: '$root/native/studio_text_shaper/wasm');
    if (proc.exitCode != 0) {
      stderr.write(proc.stdout);
      stderr.write(proc.stderr);
      return null;
    }
    return resolveModulePaths(repoRoot: root)?.$1;
  }

  static (String, String)? resolveModulePaths({String? repoRoot}) {
    final envJs = Platform.environment['STUDIO_TEXT_SHAPER_WASM_JS'];
    final roots = <String>[?repoRoot, ..._candidateRoots()];
    String? host;
    for (final root in roots) {
      final candidate = File(
        '$root/native/studio_text_shaper/wasm/studio_ot_wasm_host.js',
      );
      if (candidate.existsSync()) {
        host = candidate.path;
        break;
      }
    }
    if (host == null) return null;
    if (envJs != null && envJs.isNotEmpty && File(envJs).existsSync()) {
      return (envJs, host);
    }
    for (final root in roots) {
      final js = File(
        '$root/native/studio_text_shaper/wasm/build/studio_text_shaper.js',
      );
      final wasm = File(
        '$root/native/studio_text_shaper/wasm/build/studio_text_shaper.wasm',
      );
      if (js.existsSync() && wasm.existsSync()) {
        return (js.path, host);
      }
    }
    return null;
  }

  static void shutDown() {
    final pid = _serverPid;
    if (pid != null) {
      Process.runSync('kill', [pid.toString()]);
    }
    _serverPid = null;
    _serverPort = null;
  }

  static String? _guessRepoRoot() {
    for (final root in _candidateRoots()) {
      if (File('$root/native/studio_text_shaper/wasm/build.sh').existsSync()) {
        return root;
      }
    }
    return null;
  }

  static List<String> _candidateRoots() {
    final cwd = Directory.current.path;
    return [
      cwd,
      '$cwd/../..',
      if (Platform.script.hasAbsolutePath)
        File(Platform.script.toFilePath()).parent.path,
      '/workspace/studio-i010-web-wasm-shaping',
    ];
  }

  void _ensureServer() {
    if (_serverPort != null && _pidAlive(_serverPid)) return;
    final portFile = File(
      '${Directory.systemTemp.path}/studio-ot-wasm-$pid.port',
    );
    final logFile = File(
      '${Directory.systemTemp.path}/studio-ot-wasm-$pid.log',
    );
    if (portFile.existsSync()) portFile.deleteSync();
    final started = Process.runSync('bash', [
      '-lc',
      'nohup env STUDIO_TEXT_SHAPER_WASM_JS=${_shellQuote(moduleJsPath)} '
          'node ${_shellQuote(hostJsPath)} --port-file ${_shellQuote(portFile.path)} '
          '> ${_shellQuote(logFile.path)} 2>&1 & echo \$!',
    ]);
    if (started.exitCode != 0) {
      stderr.write(started.stdout);
      stderr.write(started.stderr);
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
    }
    final pidLine = started.stdout.toString().trim().split('\n').last.trim();
    final spawned = int.tryParse(pidLine);
    if (spawned == null) {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
    }
    _serverPid = spawned;
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(deadline)) {
      if (portFile.existsSync()) {
        final port = int.tryParse(portFile.readAsStringSync().trim());
        if (port != null && port > 0) {
          _serverPort = port;
          return;
        }
      }
      if (!_pidAlive(spawned)) {
        stderr.write(logFile.existsSync() ? logFile.readAsStringSync() : '');
        throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
      }
      sleep(const Duration(milliseconds: 20));
    }
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
  }

  static bool _pidAlive(int? processId) {
    if (processId == null) return false;
    final r = Process.runSync('kill', ['-0', processId.toString()]);
    return r.exitCode == 0;
  }

  static String _shellQuote(String value) =>
      "'${value.replaceAll("'", "'\\''")}'";

  @override
  NativeShapeResult shape({
    required List<({Uint8List bytes, String fontRef, bool licensedForFallback})>
    fonts,
    required String text,
    required String script,
    required String language,
    required String direction,
    required double fontSizePx,
  }) {
    if (fonts.isEmpty) {
      throw const StudioException('FONT_REF_REQUIRED', 'font');
    }
    _ensureServer();
    final request = jsonEncode({
      'fonts': [
        for (final font in fonts)
          {
            'bytesB64': base64Encode(font.bytes),
            'fontRef': font.fontRef,
            'licensedForFallback': font.licensedForFallback,
          },
      ],
      'text': text,
      'script': script,
      'language': language,
      'direction': direction,
      'fontSizePx': fontSizePx,
    });
    final raw = _roundTrip(request);
    return decodeWasmShapeJson(raw);
  }

  Map<String, dynamic> _roundTrip(String request) {
    if (Platform.environment['STUDIO_OT_WASM_ONESHOT'] == '1' ||
        _serverPort == null) {
      return _invokeHost(oneshot: true, request: request);
    }
    try {
      return _invokeHost(oneshot: false, request: request);
    } on StudioException {
      return _invokeHost(oneshot: true, request: request);
    }
  }

  Map<String, dynamic> _invokeHost({
    required bool oneshot,
    required String request,
  }) {
    final req = File(
      '${Directory.systemTemp.path}/studio-ot-wasm-req-$pid-${request.hashCode}.json',
    );
    final out = File('${req.path}.out');
    req.writeAsStringSync(request);
    try {
      final args = <String>[
        hostJsPath,
        if (oneshot)
          '--oneshot-file'
        else ...[
          '--client',
          '--port',
          '$_serverPort',
          '--oneshot-file',
        ],
        req.path,
        '--output-file',
        out.path,
      ];
      final proc = Process.runSync(
        'node',
        args,
        environment: {
          ...Platform.environment,
          'STUDIO_TEXT_SHAPER_WASM_JS': moduleJsPath,
        },
      );
      if (proc.exitCode != 0 || !out.existsSync()) {
        stderr.write(proc.stdout);
        stderr.write(proc.stderr);
        throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
      }
      final decoded = jsonDecode(out.readAsStringSync());
      if (decoded is! Map) {
        throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
      }
      return Map<String, dynamic>.from(decoded);
    } finally {
      if (req.existsSync()) req.deleteSync();
      if (out.existsSync()) out.deleteSync();
    }
  }
}
