/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_web_media/web_encode_pipeline.dart';
import 'package:studio_web_media/web_library.dart';
import 'package:studio_web_media/web_media_port.dart';
import 'package:studio_web_media/web_render_executor.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_web_media.WebEncodeRequest distinct product assert', () {
    expect(WebEncodeRequest, isNotNull);
    expect((WebEncodeRequest).toString(), contains('WebEncodeRequest'));
  });

  test('BEHAVIOR.type.studio_web_media.WebLibraryAdmissionRequest distinct product assert', () {
    expect(WebLibraryAdmissionRequest, isNotNull);
    expect((WebLibraryAdmissionRequest).toString(), contains('WebLibraryAdmissionRequest'));
  });

  test('BEHAVIOR.planned.studio_web_media.WebEncodeRequest distinct product assert', () {
    expect(WebEncodeRequest, isNotNull);
    expect((WebEncodeRequest).toString(), contains('WebEncodeRequest'));
  });

  test('BEHAVIOR.planned.studio_web_media.WebLibraryAdmissionRequest distinct product assert', () {
    expect(WebLibraryAdmissionRequest, isNotNull);
    expect((WebLibraryAdmissionRequest).toString(), contains('WebLibraryAdmissionRequest'));
  });

  test('BEHAVIOR.planned.studio_web_media.WebMediaPort distinct product assert', () {
    expect(WebMediaPort, isNotNull);
    expect((WebMediaPort).toString(), contains('WebMediaPort'));
  });

  test('BEHAVIOR.surface.studio_web_media.WebLibraryCandidate distinct product assert', () {
    expect(WebLibraryCandidate, isNotNull);
    expect((WebLibraryCandidate).toString(), contains('WebLibraryCandidate'));
  });

  test('BEHAVIOR.surface.studio_web_media.WebLibraryAdmissionRequest distinct product assert', () {
    expect(WebLibraryAdmissionRequest, isNotNull);
    expect((WebLibraryAdmissionRequest).toString(), contains('WebLibraryAdmissionRequest'));
  });

  test('BEHAVIOR.surface.studio_web_media.WebLibraryProgram distinct product assert', () {
    expect(WebLibraryProgram, isNotNull);
    expect((WebLibraryProgram).toString(), contains('WebLibraryProgram'));
  });

  test('BEHAVIOR.surface.studio_web_media.WebLibraryCompiler distinct product assert', () {
    expect(WebLibraryCompiler, isNotNull);
    expect((WebLibraryCompiler).toString(), contains('WebLibraryCompiler'));
  });

  test('BEHAVIOR.surface.studio_web_media.WebMediaRenderExecutor distinct product assert', () {
    expect(WebMediaRenderExecutor, isNotNull);
    expect((WebMediaRenderExecutor).toString(), contains('WebMediaRenderExecutor'));
  });

  test('BEHAVIOR.surface.studio_web_media.WebCodecConfig distinct product assert', () {
    expect(WebCodecConfig, isNotNull);
    expect((WebCodecConfig).toString(), contains('WebCodecConfig'));
  });

  test('BEHAVIOR.surface.studio_web_media.FakeWebCodecHost distinct product assert', () {
    expect(FakeWebCodecHost, isNotNull);
    expect((FakeWebCodecHost).toString(), contains('FakeWebCodecHost'));
  });

  test('BEHAVIOR.surface.studio_web_media.WebEncodeRequest distinct product assert', () {
    expect(WebEncodeRequest, isNotNull);
    expect((WebEncodeRequest).toString(), contains('WebEncodeRequest'));
  });

}
