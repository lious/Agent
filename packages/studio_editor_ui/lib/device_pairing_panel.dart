/// Settings-center device pairing entry. Native builds mount PeerPanel;
/// Web builds mount WebPeerPanel (or equivalent) plus RTC-blocked honesty,
/// alongside the read-only XD10 compute scheduling status card.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

class DevicePairingPanel extends StatelessWidget {
  const DevicePairingPanel({
    super.key,
    this.nativePeerPanel,
    this.isWeb = false,
    this.computeSchedule,
  });

  /// When non-null, shown as the native / web peer host (PeerPanel or WebPeerPanel).
  final Widget? nativePeerPanel;
  final bool isWeb;

  /// Optional read-only XD10 compute scheduling snapshot. When omitted,
  /// displays an honest standalone local-fallback snapshot.
  final ComputeSessionScheduleSnapshot? computeSchedule;

  static ComputeSessionScheduleSnapshot defaultStandaloneSnapshot() =>
      ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'local-standalone',
        localRole: ComputeSessionRole.standalone,
        connectedPeerCount: 0,
        jobs: const [],
      );

  @override
  Widget build(BuildContext context) {
    final scheduleCard = ComputeScheduleStatusCard(
      snapshot: computeSchedule ?? defaultStandaloneSnapshot(),
    );
    final honesty = ListTile(
      key: const Key('device-pairing-panel'),
      leading: const Icon(Icons.devices_other),
      title: const Text('设备配对'),
      subtitle: Text(
        isWeb
            ? 'Web：可展示邀请码与手动地址；直接 RTC 当前不可用，跨设备 Web 参与标为受阻。口令不能单独发起。'
            : (nativePeerPanel == null
                ? '原生配对面板未注入；请从应用宿主提供 PeerPanel。'
                : '已挂载本机 PeerPanel；口令不能单独发起。'),
      ),
    );
    if (nativePeerPanel == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [honesty, scheduleCard],
      );
    }
    // Hosted inside a SingleChildScrollView — do not use Expanded.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isWeb) honesty,
        KeyedSubtree(
          key: const Key('device-pairing-native-host'),
          child: nativePeerPanel!,
        ),
        scheduleCard,
      ],
    );
  }
}
