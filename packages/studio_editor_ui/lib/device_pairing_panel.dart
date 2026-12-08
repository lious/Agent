/// Settings-center device pairing entry. Native builds mount PeerPanel;
/// Web builds mount an honesty panel (RTC direct unavailable).
library;

import 'package:material_ui/material_ui.dart';

class DevicePairingPanel extends StatelessWidget {
  const DevicePairingPanel({
    super.key,
    this.nativePeerPanel,
    this.isWeb = false,
  });

  /// When non-null, shown as the native pairing host.
  final Widget? nativePeerPanel;
  final bool isWeb;

  @override
  Widget build(BuildContext context) {
    if (nativePeerPanel != null) {
      return KeyedSubtree(
        key: const Key('device-pairing-native-host'),
        child: nativePeerPanel!,
      );
    }
    return ListTile(
      key: const Key('device-pairing-panel'),
      leading: const Icon(Icons.devices_other),
      title: const Text('设备配对'),
      subtitle: Text(
        isWeb
            ? 'Web：可展示邀请码与手动地址；直接 RTC 当前不可用，跨设备 Web 参与标为受阻。口令不能单独发起。'
            : '原生配对面板未注入；请从应用宿主提供 PeerPanel。',
      ),
    );
  }
}
