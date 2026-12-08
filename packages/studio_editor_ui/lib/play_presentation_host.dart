/// Logic session host for home 「剧组」「剧本杀」entries.
/// Visual presentation remains with art design; this host only attaches
/// PlaySession state and honest persistence/LAN chips.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_play/studio_play.dart';

enum PlayPresentationKind { crew, mystery }

/// Shared session host used by both home independent entries.
final class PlayPresentationController extends ChangeNotifier {
  PlayPresentationController({
    required this.kind,
    PlaySession? session,
    this.persisted = false,
  }) : session = session ??
            (kind == PlayPresentationKind.crew
                ? PlaySession.crew(
                    id: 'crew-local',
                    namespace: Namespace('studio', 'local', 'play-crew'),
                    hostPersonId: 'host-person',
                    hostDeviceId: 'host-device',
                  )
                : PlaySession.mystery(
                    id: 'mystery-local',
                    namespace: Namespace('studio', 'local', 'play-mystery'),
                    hostPersonId: 'host-person',
                    hostDeviceId: 'host-device',
                  ));

  final PlayPresentationKind kind;
  final PlaySession session;
  bool persisted;
  String status = '本机会话已挂载；视觉呈现由美术设计页负责';

  String get title =>
      kind == PlayPresentationKind.crew ? '剧组呈现页' : '剧本杀呈现页';

  void markPersisted(bool value) {
    persisted = value;
    notifyListeners();
  }

  void setStatus(String value) {
    status = value;
    notifyListeners();
  }
}

class PlayPresentationHostPage extends StatelessWidget {
  const PlayPresentationHostPage({
    super.key,
    required this.controller,
    required this.onBack,
  });

  final PlayPresentationController controller;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Material(
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  key: Key(
                    controller.kind == PlayPresentationKind.crew
                        ? 'play-crew-host'
                        : 'play-mystery-host',
                  ),
                  leading: IconButton(
                    key: const Key('play-host-back'),
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  title: Text(controller.title),
                  subtitle: Text(controller.status),
                ),
                ListTile(
                  key: const Key('play-host-persistence'),
                  title: Text(
                    controller.persisted ? '会话已落盘（sidecar）' : '尚未持久（内存会话）',
                  ),
                  subtitle: const Text(
                    '不抬升工程库 user_version；不另起创作中心入口',
                  ),
                ),
                ListTile(
                  key: const Key('play-host-session-id'),
                  title: Text('session ${controller.session.id}'),
                ),
                const Expanded(
                  child: Center(
                    child: Text(
                      key: Key('play-host-visual-deferred'),
                      '角色牌 / 场景标记等视觉由美术设计落地；此处仅会话宿主逻辑挂钩',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
