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
  });

  final String fingerprint;
  final String passcode;
  final bool qrFitsSingle;
  final bool hostAddressKnown;
  final ValueChanged<String> onPasscodeChanged;
  final String qrPayloadPreview;

  @override
  Widget build(BuildContext context) {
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
          subtitle: Text(hostAddressKnown ? '已有主持方地址，可用口令取回邀请' : '请先通过二维码、Bonjour或手动地址找到主持方'),
          trailing: SizedBox(
            width: 120,
            child: TextField(
              key: const Key('peer-invite-passcode-input'),
              enabled: hostAddressKnown,
              decoration: const InputDecoration(hintText: '6-8位'),
              onChanged: onPasscodeChanged,
              controller: TextEditingController(text: passcode),
            ),
          ),
        ),
      ],
    );
  }
}
