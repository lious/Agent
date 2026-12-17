/// Web-safe FFmpeg LGPL hardware codec port contracts and policy.
/// This library does not import dart:io, does not statically link
/// FFmpeg, and does not mark I-016, I-017, I-018, or I-019 complete.
/// Official V-017 remainingAcceptance stays exactly:
/// 4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。
/// Official V-025 remainingAcceptance stays exactly:
/// 已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。
library;

export 'src/apple_bridge.dart';
export 'src/android_bridge.dart';
export 'src/codes.dart';
export 'src/diagnostics_report.dart';
export 'src/ledger.dart';
export 'src/linux_bridge.dart';
export 'src/policy.dart';
export 'src/port.dart';
export 'src/windows_bridge.dart';
