import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

/// Convert actual native stream facts into the unchanged ProjectDocument schema.
Map<String, dynamic> streamDocument(
  Map<String, dynamic> raw, {
  required String assetId,
}) {
  final video = raw['type'] == 'video';
  if (video && raw['rotation'] == true) {
    throw const StudioException('ROTATION_POLICY_REQUIRED');
  }
  if (video && raw['hasAlpha'] != false) {
    throw const StudioException('ALPHA_POLICY_REQUIRED');
  }
  final tb = raw['timeBase'], dtb = raw['durationTimeBase'], fps = raw['fps'];
  return {
    'id': '$assetId:stream-${raw['index']}',
    'type': raw['type'],
    'codec': raw['codec'],
    'profile': raw['profile'],
    'width': video ? raw['width'] : null,
    'height': video ? raw['height'] : null,
    'pixelFormat': video ? raw['pixelFormat'] : null,
    'timeBase': Q.of(tb['n'] as int, tb['d'] as int).toJson(),
    'startPTS': raw['startPTS'],
    'duration': Q(
      BigInt.parse(raw['durationTicks'] as String) *
          BigInt.from(dtb['n'] as int),
      BigInt.from(dtb['d'] as int),
    ).toJson(),
    'nominalFrameRate': video && fps['n'] > 0 && fps['d'] > 0 ? fps : null,
    'variableFrameRate': raw['variableFrameRate'] ?? true,
    'rotationDeg': 0,
    'color': video
        ? {
            'primaries': raw['primaries'],
            'transfer': raw['transfer'],
            'matrix': raw['matrix'],
            'range': raw['range'],
            'bitDepth': raw['bitDepth'],
            'alpha': 'none',
          }
        : null,
    'sampleRate': video ? null : raw['sampleRate'],
    'channels': video ? null : raw['channels'],
    'channelLayout': video ? null : raw['channelLayout'],
  };
}
