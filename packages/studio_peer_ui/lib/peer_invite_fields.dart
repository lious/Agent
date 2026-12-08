import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// True only when [expected] is a known guide/invite fingerprint and [typed]
/// matches it exactly. An empty expected value never counts as confirmed —
/// typing any 64-character string alone is not fingerprint confirmation.
bool peerFingerprintConfirmed({
  required String typed,
  required String expected,
}) {
  final want = expected.trim();
  final got = typed.trim();
  if (want.isEmpty || got.isEmpty) return false;
  return got == want;
}

/// Logic fields for QR / passcode / fingerprint. Visual polish is art's job.
class PeerInviteLogicFields extends StatelessWidget {
  const PeerInviteLogicFields({
    super.key,
    required this.fingerprint,
    required this.passcode,
    required this.qrFitsSingle,
    required this.onPasscodeChanged,
    required this.hostAddressKnown,
    this.qrPayloadPreview = '',
    this.publicInvitePayload = '',
    this.fingerprintConfirmed = false,
    this.onLookupPasscode,
    this.lookupEnabled = true,
    this.lookupBlockedReason,
  });

  final String fingerprint;
  final String passcode;
  final bool qrFitsSingle;
  final bool hostAddressKnown;
  final ValueChanged<String> onPasscodeChanged;
  /// Short capacity hint (may equal [publicInvitePayload]).
  final String qrPayloadPreview;
  /// Full public invite JSON for copy/paste/scan. Never contains private keys.
  final String publicInvitePayload;
  final bool fingerprintConfirmed;
  final VoidCallback? onLookupPasscode;
  final bool lookupEnabled;
  final String? lookupBlockedReason;

  @override
  Widget build(BuildContext context) {
    final canLookup = lookupEnabled &&
        hostAddressKnown &&
        fingerprintConfirmed &&
        onLookupPasscode != null &&
        passcode.trim().length >= 6;
    final invite = publicInvitePayload.isNotEmpty
        ? publicInvitePayload
        : qrPayloadPreview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          key: const Key('peer-invite-fingerprint'),
          title: const Text('完整证书指纹（须人工核对）'),
          subtitle: SelectableText(fingerprint),
        ),
        ListTile(
          key: const Key('peer-invite-qr-capacity'),
          title: Text(qrFitsSingle ? '二维码可单张承载公开邀请' : '二维码容量不足：请粘贴或拆分'),
          subtitle: Text(
            invite.isEmpty
                ? '公开邀请不含私钥；主持方生成后可在此复制载荷'
                : '载荷 ${invite.length} 字符（图像留给美术；此处提供可复制公开邀请）',
          ),
        ),
        if (invite.isNotEmpty) ...[
          const ListTile(
            dense: true,
            title: Text('公开邀请载荷（可复制/粘贴；不含私钥）'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SelectableText(
              invite,
              key: const Key('peer-invite-public-payload'),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              key: const Key('peer-invite-copy-payload'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: invite));
              },
              child: const Text('复制公开邀请'),
            ),
          ),
        ],
        ListTile(
          key: const Key('peer-invite-passcode'),
          title: const Text('数字口令（仅索引，不能单独发起）'),
          subtitle: Text(
            !hostAddressKnown
                ? '请先通过二维码、引导连接、发现或粘贴邀请找到主持方'
                : (!fingerprintConfirmed
                    ? '请先独立确认完整指纹，确认前不会发出口令查询'
                    : '已有主持方地址且指纹已确认，可用口令取回公开邀请'),
          ),
          trailing: SizedBox(
            width: 120,
            child: TextField(
              key: const Key('peer-invite-passcode-input'),
              enabled: hostAddressKnown && lookupEnabled,
              decoration: const InputDecoration(hintText: '6-8位'),
              onChanged: onPasscodeChanged,
              controller: TextEditingController(text: passcode),
            ),
          ),
        ),
        if (lookupBlockedReason != null)
          ListTile(
            key: const Key('peer-invite-lookup-blocked'),
            dense: true,
            title: Text(lookupBlockedReason!),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            key: const Key('peer-invite-passcode-lookup'),
            onPressed: canLookup ? onLookupPasscode : null,
            child: const Text('用口令取回公开邀请'),
          ),
        ),
      ],
    );
  }
}
