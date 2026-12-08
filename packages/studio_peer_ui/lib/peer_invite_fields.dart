import 'package:material_ui/material_ui.dart';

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
  final String qrPayloadPreview;
  /// True only after the user independently typed/confirmed the full fingerprint.
  final bool fingerprintConfirmed;
  final VoidCallback? onLookupPasscode;
  /// Web may keep the button visible but disabled with an honesty reason.
  final bool lookupEnabled;
  final String? lookupBlockedReason;

  @override
  Widget build(BuildContext context) {
    final canLookup = lookupEnabled &&
        hostAddressKnown &&
        fingerprintConfirmed &&
        onLookupPasscode != null &&
        passcode.trim().length >= 6;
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
            qrPayloadPreview.isEmpty
                ? '公开邀请不含私钥'
                : '预览 ${qrPayloadPreview.length} 字符',
          ),
        ),
        ListTile(
          key: const Key('peer-invite-passcode'),
          title: const Text('数字口令（仅索引，不能单独发起）'),
          subtitle: Text(
            !hostAddressKnown
                ? '请先通过二维码、Bonjour或手动地址找到主持方'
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
