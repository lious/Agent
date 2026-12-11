import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

Future<Map<String, dynamic>> ffprobeVideo(String path) async {
  final r = await Process.run('ffprobe', [
    '-v',
    'error',
    '-select_streams',
    'v:0',
    '-show_entries',
    'stream=width,height,r_frame_rate,avg_frame_rate,nb_frames',
    '-show_entries',
    'format=duration',
    '-count_frames',
    '-of',
    'json',
    path,
  ]);
  expect(r.exitCode, 0, reason: r.stderr.toString());
  return jsonDecode(r.stdout as String) as Map<String, dynamic>;
}

(int n, int d) parseRate(String rate) {
  final parts = rate.split('/');
  if (parts.length == 1) return (int.parse(parts[0]), 1);
  return (int.parse(parts[0]), int.parse(parts[1]));
}

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final skip = lib == null || lib.isEmpty || !File(lib).existsSync();

  Future<StudioWorkspace> openWorkspace(Directory root) async {
    final w = StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: 'export-selection',
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );
    w.openDemo();
    // Short 320x180 @ 30fps, 1s, with bt709 tags required by export.
    final clip = File('${root.path}/clip.mp4');
    final gen = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-y',
      '-f',
      'lavfi',
      '-i',
      'color=c=white:s=320x180:r=30:d=1',
      '-vf',
      'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
      '-c:v',
      'libx264',
      '-pix_fmt',
      'yuv420p',
      '-color_primaries',
      'bt709',
      '-color_trc',
      'bt709',
      '-colorspace',
      'bt709',
      '-color_range',
      'tv',
      '-an',
      clip.path,
    ]);
    expect(gen.exitCode, 0, reason: '${gen.stderr}');
    await w.importVideo(
      LocalFileGrant.fromUserSelection(clip),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
    return w;
  }

  test(
    'exportVideo without selection keeps canvas size and sequence fps',
    () async {
      final root = Directory.systemTemp.createTempSync('export-sel-raw-');
      final w = await openWorkspace(root);
      try {
        final seq = w.current.toJson()['sequences'][0] as Map;
        final canvasW = seq['canvas']['width'] as int;
        final canvasH = seq['canvas']['height'] as int;
        final fpsN = seq['frameRate']['n'] as int;
        final fpsD = seq['frameRate']['d'] as int;
        final out = File('${root.path}/raw.mp4');
        await w.exportVideo(out);
        expect(out.existsSync(), isTrue);
        final info = await ffprobeVideo(out.path);
        final stream = (info['streams'] as List).first as Map<String, dynamic>;
        expect(stream['width'], canvasW);
        expect(stream['height'], canvasH);
        final (rn, rd) = parseRate(stream['r_frame_rate'] as String);
        expect(
          rn * fpsD,
          fpsN * rd,
          reason: 'r_frame_rate=${stream['r_frame_rate']}',
        );
        final dur = double.parse(info['format']['duration'] as String);
        expect(dur, closeTo(1.0, 0.15));
      } finally {
        await w.closeAsync();
        root.deleteSync(recursive: true);
      }
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );

  test('exportVideo same-aspect lower res changes probed size, keeps fps and duration', () async {
    final root = Directory.systemTemp.createTempSync('export-sel-160-');
    final w = await openWorkspace(root);
    try {
      final seq = w.current.toJson()['sequences'][0] as Map;
      final fpsN = seq['frameRate']['n'] as int;
      final fpsD = seq['frameRate']['d'] as int;
      final out = File('${root.path}/160x90.mp4');
      await w.exportVideo(
        out,
        outputSelection: ExportOutputSelection(
          resolution: ExportResolutionOption.custom,
          customWidth: 160,
          customHeight: 90,
        ),
      );
      final info = await ffprobeVideo(out.path);
      final stream = (info['streams'] as List).first as Map<String, dynamic>;
      expect(stream['width'], 160);
      expect(stream['height'], 90);
      final (rn, rd) = parseRate(stream['r_frame_rate'] as String);
      expect(rn * fpsD, fpsN * rd);
      final dur = double.parse(info['format']['duration'] as String);
      expect(dur, closeTo(1.0, 0.2));
    } finally {
      await w.closeAsync();
      root.deleteSync(recursive: true);
    }
  }, skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false);

  test(
    'exportVideo different aspect 90x160 centers; fps24 remaps rate '
    '(compare at output 90x160; letterbox separately booked)',
    () async {
      final root = Directory.systemTemp.createTempSync('export-sel-24-');
      final w = await openWorkspace(root);
      try {
        final out = File('${root.path}/out24.mp4');
        await w.exportVideo(
          out,
          outputSelection: ExportOutputSelection(
            resolution: ExportResolutionOption.custom,
            customWidth: 90,
            customHeight: 160,
            frameRate: ExportFrameRateOption.fps24,
          ),
        );
        final info = await ffprobeVideo(out.path);
        final stream = (info['streams'] as List).first as Map<String, dynamic>;
        expect(stream['width'], 90);
        expect(stream['height'], 160);
        final (rn, rd) = parseRate(stream['r_frame_rate'] as String);
        expect(
          rn * 1,
          24 * rd,
          reason: 'r_frame_rate=${stream['r_frame_rate']}',
        );
        final dur = double.parse(info['format']['duration'] as String);
        expect(dur, closeTo(1.0, 0.25));
        // Corners black, center bright — same checks as pre-regression; decode domain.
        final rgb = '${root.path}/f.rgb';
        final fr = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-y',
          '-i',
          out.path,
          '-vf',
          r'select=eq(n\,0)',
          '-frames:v',
          '1',
          '-pix_fmt',
          'rgb24',
          '-f',
          'rawvideo',
          rgb,
        ]);
        expect(fr.exitCode, 0, reason: fr.stderr.toString());
        final bytes = await File(rgb).readAsBytes();
        expect(bytes.length, 90 * 160 * 3);
        expect(bytes[0], lessThan(20));
        final i = (80 * 90 + 45) * 3;
        expect(bytes[i], greaterThan(200));
      } finally {
        await w.closeAsync();
        root.deleteSync(recursive: true);
      }
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );

  test('exportVideo fps30->fps60 keeps duration and reports 60 fps', () async {
    final root = Directory.systemTemp.createTempSync('export-sel-60-');
    final w = await openWorkspace(root);
    try {
      final out = File('${root.path}/out60.mp4');
      await w.exportVideo(
        out,
        outputSelection: ExportOutputSelection(
          frameRate: ExportFrameRateOption.fps60,
        ),
      );
      final info = await ffprobeVideo(out.path);
      final stream = (info['streams'] as List).first as Map<String, dynamic>;
      final seq = w.current.toJson()['sequences'][0] as Map;
      expect(stream['width'], seq['canvas']['width']);
      expect(stream['height'], seq['canvas']['height']);
      final (rn, rd) = parseRate(stream['r_frame_rate'] as String);
      expect(rn * 1, 60 * rd, reason: 'r_frame_rate=${stream['r_frame_rate']}');
      final dur = double.parse(info['format']['duration'] as String);
      expect(dur, closeTo(1.0, 0.25));
    } finally {
      await w.closeAsync();
      root.deleteSync(recursive: true);
    }
  }, skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false);
}
