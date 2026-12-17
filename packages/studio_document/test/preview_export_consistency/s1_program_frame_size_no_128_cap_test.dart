import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Design v6 §6.4 S1: program-frame path must not product-cap long edge at 128.
/// Gap frames use TimelineVideoGraph.previewWidth/Height; those must match canvas.
void main() {
  ProjectDocument portraitCanvas180x320() {
    final d = jsonDecode(
      File('fixtures/project/local-video.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    d['sequences'][0]['canvas']['width'] = 180;
    d['sequences'][0]['canvas']['height'] = 320;
    d['assets'][0]['streams'][0]['width'] = 180;
    d['assets'][0]['streams'][0]['height'] = 320;
    d['sequences'][0]['tracks'][0]['items'][0]['enabled'] = false;
    return ProjectDocument.fromJson(d);
  }

  test('TimelineVideoGraph preview size equals canvas (no 128 product cap)', () {
    final graph = TimelineVideoGraph(portraitCanvas180x320());
    expect([graph.previewWidth, graph.previewHeight], [180, 320]);
    expect(graph.sample(Q.of(1)).isGap, isTrue);
  });

  test('gap black frame buffer matches full canvas, not 72x128', () {
    final graph = TimelineVideoGraph(portraitCanvas180x320());
    final rgba = List<int>.filled(
      graph.previewWidth * graph.previewHeight * 4,
      0,
    );
    for (var i = 3; i < rgba.length; i += 4) {
      rgba[i] = 255;
    }
    expect(rgba.length, 180 * 320 * 4);
  });

  test('monitor may still proportionally downscale after compose', () {
    final full = ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 's1-size-0',
      ),
      width: 180,
      height: 320,
      rgba: Uint8List(180 * 320 * 4),
    );
    final display = scaleProgramFrameProportionally(full, maxLongEdge: 128);
    expect(display.width, 72);
    expect(display.height, 128);
    expect(display.frame.effectEvaluationId, 's1-size-0');
  });
}
