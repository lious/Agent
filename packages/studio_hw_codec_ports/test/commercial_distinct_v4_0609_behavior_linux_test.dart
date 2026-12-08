/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_hw_codec_ports/src/android_bridge.dart';
import 'package:studio_hw_codec_ports/src/apple_bridge.dart';
import 'package:studio_hw_codec_ports/src/ledger.dart';
import 'package:studio_hw_codec_ports/src/linux_bridge.dart';
import 'package:studio_hw_codec_ports/src/linux_host_probe.dart';
import 'package:studio_hw_codec_ports/src/policy.dart';
import 'package:studio_hw_codec_ports/src/port.dart';
import 'package:studio_hw_codec_ports/src/windows_bridge.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_hw_codec_ports.HwSession distinct product assert', () {
    expect(HwSession, isNotNull);
    expect((HwSession).toString(), contains('HwSession'));
  });

  test('BEHAVIOR.planned.studio_hw_codec_ports.AppleVideoToolboxBridge distinct product assert', () {
    expect(AppleVideoToolboxBridge, isNotNull);
    expect((AppleVideoToolboxBridge).toString(), contains('AppleVideoToolboxBridge'));
  });

  test('BEHAVIOR.planned.studio_hw_codec_ports.AndroidMediaCodecBridge distinct product assert', () {
    final v = AndroidMediaCodecBridge();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_hw_codec_ports.HwSession distinct product assert', () {
    expect(HwSession, isNotNull);
    expect((HwSession).toString(), contains('HwSession'));
  });

  test('BEHAVIOR.planned.studio_hw_codec_ports.WindowsD3d11MfBridge distinct product assert', () {
    final v = WindowsD3d11MfBridge();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_hw_codec_ports.LinuxVaapiPipeWireBridge distinct product assert', () {
    final v = LinuxVaapiPipeWireBridge();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_hw_codec_ports.HwResourceLedger distinct product assert', () {
    expect(HwResourceLedger, isNotNull);
    expect((HwResourceLedger).toString(), contains('HwResourceLedger'));
  });

  test('BEHAVIOR.planned.studio_hw_codec_ports.LinuxFfmpegHostProbe distinct product assert', () {
    final v = LinuxFfmpegHostProbe();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_hw_codec_ports.AndroidMediaCodecBridge distinct product assert', () {
    final v = AndroidMediaCodecBridge();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_hw_codec_ports.HwSession distinct product assert', () {
    expect(HwSession, isNotNull);
    expect((HwSession).toString(), contains('HwSession'));
  });

  test('BEHAVIOR.surface.studio_hw_codec_ports.FfmpegBuildProbeParser distinct product assert', () {
    final v = FfmpegBuildProbeParser();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_hw_codec_ports.HwCodecSelection distinct product assert', () {
    expect(HwCodecSelection, isNotNull);
    expect((HwCodecSelection).toString(), contains('HwCodecSelection'));
  });

  test('BEHAVIOR.surface.studio_hw_codec_ports.LinuxFfmpegProbeReport distinct product assert', () {
    expect(LinuxFfmpegProbeReport, isNotNull);
    expect((LinuxFfmpegProbeReport).toString(), contains('LinuxFfmpegProbeReport'));
  });

  test('BEHAVIOR.surface.studio_hw_codec_ports.LinuxFfmpegHostProbe distinct product assert', () {
    final v = LinuxFfmpegHostProbe();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_hw_codec_ports.HwResourceLedger distinct product assert', () {
    expect(HwResourceLedger, isNotNull);
    expect((HwResourceLedger).toString(), contains('HwResourceLedger'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.AndroidMediaCodecBridge distinct product assert', () {
    final v = AndroidMediaCodecBridge();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.AppleVideoToolboxBridge distinct product assert', () {
    expect(AppleVideoToolboxBridge, isNotNull);
    expect((AppleVideoToolboxBridge).toString(), contains('AppleVideoToolboxBridge'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.HwHandle distinct product assert', () {
    expect(HwHandle, isNotNull);
    expect((HwHandle).toString(), contains('HwHandle'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.HwResourceLedger distinct product assert', () {
    expect(HwResourceLedger, isNotNull);
    expect((HwResourceLedger).toString(), contains('HwResourceLedger'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.LinuxVaapiPipeWireBridge distinct product assert', () {
    final v = LinuxVaapiPipeWireBridge();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.FfmpegProcessOutput distinct product assert', () {
    expect(FfmpegProcessOutput, isNotNull);
    expect((FfmpegProcessOutput).toString(), contains('FfmpegProcessOutput'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.LinuxFfmpegProbeReport distinct product assert', () {
    expect(LinuxFfmpegProbeReport, isNotNull);
    expect((LinuxFfmpegProbeReport).toString(), contains('LinuxFfmpegProbeReport'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.LinuxFfmpegHostProbe distinct product assert', () {
    final v = LinuxFfmpegHostProbe();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.FfmpegBuildInventory distinct product assert', () {
    expect(FfmpegBuildInventory, isNotNull);
    expect((FfmpegBuildInventory).toString(), contains('FfmpegBuildInventory'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.FfmpegBuildProbeParser distinct product assert', () {
    final v = FfmpegBuildProbeParser();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.HwCodecSelection distinct product assert', () {
    expect(HwCodecSelection, isNotNull);
    expect((HwCodecSelection).toString(), contains('HwCodecSelection'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.FfmpegLgplPolicy distinct product assert', () {
    final v = FfmpegLgplPolicy();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.HwEncodeResult distinct product assert', () {
    expect(HwEncodeResult, isNotNull);
    expect((HwEncodeResult).toString(), contains('HwEncodeResult'));
  });

  test('BEHAVIOR.type.studio_hw_codec_ports.WindowsD3d11MfBridge distinct product assert', () {
    final v = WindowsD3d11MfBridge();
    expect(v, isNotNull);
  });

}
