/// 5-locale strongly typed string catalog for DevicePairingPanel (Slice X44).
/// Pure Dart / Web-safe, reuses WorkbenchLocaleScope.maybeOf(context),
/// defaults to zh-CN with 100% legacy Chinese copy compatibility.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

@immutable
final class DevicePairingPanelStrings {
  const DevicePairingPanelStrings({
    required this.panelTitle,
    required this.subtitleWeb,
    required this.subtitleMissingNative,
    required this.subtitleMountedNative,
    required this.statusLiveAlert,
    required this.statusCollabOnline,
    required this.statusWebRestricted,
    required this.statusHostMounted,
    required this.statusStandalone,
    required this.copySummary,
    required this.copiedSummary,
    required this.sectionAll,
    required this.sectionCompute,
    required this.sectionHandoff,
    required this.handoffEmptyNotice,
    required this.roleLabel,
    required this.connectedPeersPrefix,
    required this.connectedPeersSuffix,
    required this.directRtcUnavailable,
  });

  final String panelTitle;
  final String subtitleWeb;
  final String subtitleMissingNative;
  final String subtitleMountedNative;
  final String statusLiveAlert;
  final String statusCollabOnline;
  final String statusWebRestricted;
  final String statusHostMounted;
  final String statusStandalone;
  final String copySummary;
  final String copiedSummary;
  final String sectionAll;
  final String sectionCompute;
  final String sectionHandoff;
  final String handoffEmptyNotice;
  final String roleLabel;
  final String connectedPeersPrefix;
  final String connectedPeersSuffix;
  final String directRtcUnavailable;

  String translateOverviewStatus(String canonicalLabel) => switch (canonicalLabel) {
        '状态：实时告警' => statusLiveAlert,
        '状态：协同在线' => statusCollabOnline,
        '状态：Web受限只读' => statusWebRestricted,
        '状态：宿主已挂载' => statusHostMounted,
        '状态：单机本地' => statusStandalone,
        _ => canonicalLabel,
      };

  String formatLegacyStatusBadge({
    required String roleName,
    required int connectedPeerCount,
  }) {
    if (this == _zhHans) {
      return '$roleLabel: $roleName · '
          '$connectedPeersPrefix $connectedPeerCount $connectedPeersSuffix · '
          '$directRtcUnavailable';
    }
    return '$roleLabel: $roleName · '
        '$connectedPeersPrefix: $connectedPeerCount$connectedPeersSuffix · '
        '$directRtcUnavailable';
  }

  static DevicePairingPanelStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return forLocale(store?.locale ?? StudioUiLocale.zhHans);
  }

  static DevicePairingPanelStrings forLocale(StudioUiLocale locale) =>
      switch (locale) {
        StudioUiLocale.zhHans => _zhHans,
        StudioUiLocale.en => _en,
        StudioUiLocale.ja => _ja,
        StudioUiLocale.es => _es,
        StudioUiLocale.ar => _ar,
      };

  static const _zhHans = DevicePairingPanelStrings(
    panelTitle: '设备配对',
    subtitleWeb:
        'Web：可展示邀请码与手动地址；直接 RTC 当前不可用，跨设备 Web 参与标为受阻。口令不能单独发起。',
    subtitleMissingNative: '原生配对面板未注入；请从应用宿主提供 PeerPanel。',
    subtitleMountedNative: '已挂载本机 PeerPanel；口令不能单独发起。',
    statusLiveAlert: '状态：实时告警',
    statusCollabOnline: '状态：协同在线',
    statusWebRestricted: '状态：Web受限只读',
    statusHostMounted: '状态：宿主已挂载',
    statusStandalone: '状态：单机本地',
    copySummary: '复制配对摘要',
    copiedSummary: '已复制配对摘要',
    sectionAll: '全部',
    sectionCompute: '配对与调度',
    sectionHandoff: '工程交接',
    handoffEmptyNotice: '当前宿主未挂载工程交接向导。',
    roleLabel: '角色',
    connectedPeersPrefix: '已连',
    connectedPeersSuffix: '台',
    directRtcUnavailable: '直接RTC不可用',
  );

  static const _en = DevicePairingPanelStrings(
    panelTitle: 'Device Pairing',
    subtitleWeb:
        'Web: invite code & manual address are visible; direct RTC is unavailable and cross-device Web participation is blocked. Passphrase alone cannot initiate.',
    subtitleMissingNative:
        'Native pairing panel not injected; provide PeerPanel from the app host.',
    subtitleMountedNative:
        'Local PeerPanel mounted; passphrase alone cannot initiate.',
    statusLiveAlert: 'Status: Live Alert',
    statusCollabOnline: 'Status: Collab Online',
    statusWebRestricted: 'Status: Web Restricted (Read-Only)',
    statusHostMounted: 'Status: Host Mounted',
    statusStandalone: 'Status: Standalone Local',
    copySummary: 'Copy Pairing Summary',
    copiedSummary: 'Pairing summary copied',
    sectionAll: 'All',
    sectionCompute: 'Pairing & Schedule',
    sectionHandoff: 'Project Handoff',
    handoffEmptyNotice: 'Project handoff wizard is not mounted in this host.',
    roleLabel: 'Role',
    connectedPeersPrefix: 'Peers',
    connectedPeersSuffix: '',
    directRtcUnavailable: 'Direct RTC unavailable',
  );

  static const _ja = DevicePairingPanelStrings(
    panelTitle: 'デバイスペアリング',
    subtitleWeb:
        'Web：招待コードと手動アドレスを表示可能。直接 RTC は現在利用不可のため Web クロスデバイス参加は制限されます。パスフレーズ単独では開始できません。',
    subtitleMissingNative:
        'ネイティブペアリングパネル未注入。アプリホストから PeerPanel を提供してください。',
    subtitleMountedNative:
        'ローカル PeerPanel 接続済み。パスフレーズ単独では開始できません。',
    statusLiveAlert: '状態：ライブ警告',
    statusCollabOnline: '状態：共同オンライン',
    statusWebRestricted: '状態：Web 制限読み取り専用',
    statusHostMounted: '状態：ホスト接続済み',
    statusStandalone: '状態：ローカル単体',
    copySummary: 'ペアリング要約をコピー',
    copiedSummary: 'ペアリング要約をコピーしました',
    sectionAll: 'すべて',
    sectionCompute: 'ペアリングとスケジュール',
    sectionHandoff: 'プロジェクト引継ぎ',
    handoffEmptyNotice: '現在のホストにはプロジェクト引継ぎウィザードが未接続です。',
    roleLabel: '役割',
    connectedPeersPrefix: '接続',
    connectedPeersSuffix: '台',
    directRtcUnavailable: '直接 RTC 利用不可',
  );

  static const _es = DevicePairingPanelStrings(
    panelTitle: 'Emparejamiento de dispositivos',
    subtitleWeb:
        'Web: muestra código de invitación y dirección manual; RTC directo no está disponible y la participación Web multi-dispositivo está bloqueada. La frase clave sola no puede iniciar.',
    subtitleMissingNative:
        'Panel de emparejamiento nativo no inyectado; proporcione PeerPanel desde el host.',
    subtitleMountedNative:
        'PeerPanel local montado; la frase clave sola no puede iniciar.',
    statusLiveAlert: 'Estado: Alerta en vivo',
    statusCollabOnline: 'Estado: Colaboración en línea',
    statusWebRestricted: 'Estado: Web restringido (solo lectura)',
    statusHostMounted: 'Estado: Host montado',
    statusStandalone: 'Estado: Local independiente',
    copySummary: 'Copiar resumen de emparejamiento',
    copiedSummary: 'Resumen de emparejamiento copiado',
    sectionAll: 'Todo',
    sectionCompute: 'Emparejamiento y agenda',
    sectionHandoff: 'Entrega de proyecto',
    handoffEmptyNotice:
        'El asistente de entrega de proyecto no está montado en este host.',
    roleLabel: 'Rol',
    connectedPeersPrefix: 'Nodos',
    connectedPeersSuffix: '',
    directRtcUnavailable: 'RTC directo no disponible',
  );

  static const _ar = DevicePairingPanelStrings(
    panelTitle: 'إقران الأجهزة',
    subtitleWeb:
        'الويب: يعرض رمز الدعوة والعنوان اليدوي؛ اتصال RTC المباشر غير متاح ومشاركة الويب عبر الأجهزة محظورة. لا يمكن لعبارة المرور وحدها بدء الاتصال.',
    subtitleMissingNative:
        'لم يتم حقن لوحة الإقران الأصلية؛ يرجى توفير PeerPanel من مضيف التطبيق.',
    subtitleMountedNative:
        'تم ربط PeerPanel المحلي؛ لا يمكن لعبارة المرور وحدها بدء الاتصال.',
    statusLiveAlert: 'الحالة: تنبيه مباشر',
    statusCollabOnline: 'الحالة: تعاون متصل',
    statusWebRestricted: 'الحالة: ويب مقيد (للقراءة فقط)',
    statusHostMounted: 'الحالة: المضيف متصل',
    statusStandalone: 'الحالة: محلي مستقل',
    copySummary: 'نسخ ملخص الإقران',
    copiedSummary: 'تم نسخ ملخص الإقران',
    sectionAll: 'الكل',
    sectionCompute: 'الإقران والجدولة',
    sectionHandoff: 'تسليم المشروع',
    handoffEmptyNotice: 'معالج تسليم المشروع غير مثبت في هذا المضيف.',
    roleLabel: 'الدور',
    connectedPeersPrefix: 'الأقران',
    connectedPeersSuffix: '',
    directRtcUnavailable: 'RTC المباشر غير متاح',
  );
}
