import 'package:studio_contracts/studio_contracts.dart';

import 'types.dart';

enum RenderTarget { preview, export }

/// TextNode identity from s4: cueId / glyphRunHash. Preview and export
/// must attach the same node to the same RenderGraph. FFmpeg drawtext
/// assembly at export time is refused.
final class TextNodeIdentity {
  const TextNodeIdentity({required this.cueId, required this.glyphRunHash});

  final String cueId, glyphRunHash;

  Map<String, String> get fields => {'cueId': cueId, 'glyphRunHash': glyphRunHash};
}

final class SharedTextGraph {
  const SharedTextGraph();

  bool get ffmpegDrawtextUsed => false;
  bool get burnInOpened => false;
  bool get sourceIntervalCropOpened => false;

  TextNodeIdentity nodeFor(ShapedText shaped, RenderTarget target) {
    // Target is accepted only so preview and export share this path.
    return TextNodeIdentity(
      cueId: shaped.cueId,
      glyphRunHash: shaped.glyphRunHash,
    );
  }

  TextNodeIdentity exportWithoutDrawtext({
    required ShapedText shaped,
    bool assembleFfmpegDrawtext = false,
  }) {
    if (assembleFfmpegDrawtext) {
      throw const StudioException('FFMPEG_DRAWTEXT_FORBIDDEN', 'export');
    }
    return nodeFor(shaped, RenderTarget.export);
  }
}
