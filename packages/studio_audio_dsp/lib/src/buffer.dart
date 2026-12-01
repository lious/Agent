/// Planar audio buffer used by the DSP nodes. Web-safe: no dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

final class AudioBuffer {
  AudioBuffer({
    required this.sampleRate,
    required List<List<double>> planes,
  }) : planes = [for (final plane in planes) List<double>.from(plane)] {
    if (sampleRate <= 0 || this.planes.isEmpty) {
      throw const StudioException(dspUnsupportedLayout, 'buffer');
    }
    final frames = this.planes.first.length;
    for (final plane in this.planes) {
      if (plane.length != frames) {
        throw const StudioException(dspUnsupportedLayout, 'buffer');
      }
      for (final sample in plane) {
        if (!sample.isFinite) {
          throw const StudioException(dspNonFiniteInput, 'buffer');
        }
      }
    }
  }

  factory AudioBuffer.stereo(
    List<double> left,
    List<double> right, {
    required int sampleRate,
  }) {
    return AudioBuffer(sampleRate: sampleRate, planes: [left, right]);
  }

  factory AudioBuffer.silence({
    required int sampleRate,
    required int frames,
    int channels = 2,
  }) {
    return AudioBuffer(
      sampleRate: sampleRate,
      planes: [
        for (var channel = 0; channel < channels; channel++)
          List<double>.filled(frames, 0),
      ],
    );
  }

  final int sampleRate;
  final List<List<double>> planes;

  int get channels => planes.length;
  int get frames => planes.first.length;

  AudioBuffer copy() => AudioBuffer(sampleRate: sampleRate, planes: planes);
}
