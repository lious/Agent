import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback = '/workspace/agent-media-native-peer/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

NormalizedTimelineSnapshot _snap(
  ProjectDocument doc, {
  Map<String, dynamic>? fixedProjectJson,
}) {
  final tracks = (doc.toJson()['sequences'] as List).first['tracks'] as List;
  final items = <Map<String, dynamic>>[];
  for (final t in tracks) {
    if (t['kind'] == 'video') {
      items.addAll((t['items'] as List).cast<Map<String, dynamic>>());
    }
  }
  return NormalizedTimelineSnapshot(
    mediaVersionsByClipId: {
      for (final c in items)
        if (c['source'] != null)
          c['id'] as String: c['source']['version'] as String,
    },
    captionEntries: const [],
    captionFonts: const [],
    clipGainsByClipId: const {},
    includeEmbeddedAudioInProgramAudio: false,
    fixedProjectJson: fixedProjectJson,
  );
}

String _firstVideoClipId(ProjectDocument doc) {
  final tracks = (doc.toJson()['sequences'] as List).first['tracks'] as List;
  for (final t in tracks) {
    if (t['kind'] == 'video') {
      final items = t['items'] as List;
      if (items.isNotEmpty) return items.first['id'] as String;
    }
  }
  throw StateError('no video clip');
}

void main() {
  final lib = _mediaLibrary();

  test(
    'S1NativeCpuFrameSource samples fixedProjectJson snapshot, not later live edits',
    () async {
      if (lib == null) {
        fail('native library unavailable');
      }
      final root = Directory.systemTemp.createTempSync('s1-fixed-snap-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=red:s=128x72:r=30:d=1',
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
        '-y',
        clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's1-fixed',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);

      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final frozenJson = jsonDecode(jsonEncode(w.current.toJson()))
          as Map<String, dynamic>;
      final clipId = _firstVideoClipId(w.current);

      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: source,
      );

      final exportInput = ProgramCompositorInput(
        snapshot: _snap(w.current, fixedProjectJson: frozenJson),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );
      final exportPixels = await compositor.composePixels(exportInput);
      expect(exportPixels.rgba[0], greaterThan(exportPixels.rgba[2]));

      // Live project changes after export task fixed the document.
      w.edit(DeleteClip(clipId), expectedRevision: w.current.revision);

      final stillExport = await compositor.composePixels(exportInput);
      expect(
        stillExport.rgba[0],
        greaterThan(stillExport.rgba[2]),
        reason: 'export must keep frozen red compose after live delete',
      );

      final liveInput = ProgramCompositorInput(
        snapshot: _snap(w.current),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );
      final livePixels = await compositor.composePixels(liveInput);
      expect(
        livePixels.frame.effectEvaluationId,
        isNot(stillExport.frame.effectEvaluationId),
        reason: 'live and export must use independent document hashes',
      );
      // After delete, live should not still be the red media frame.
      expect(
        livePixels.rgba[0],
        lessThan(stillExport.rgba[0]),
        reason: 'monitor follows live emptied/gap timeline, not frozen red',
      );
    },
  );
}
