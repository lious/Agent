import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_play/studio_play.dart';
import 'package:test/test.dart';

void main() {
  test('scopesForRegisteredDevice is null when peer device is not on session',
      () {
    final session = PlaySession.crew(
      id: 'crew-1',
      namespace: Namespace('studio', 'local', 'play'),
      hostPersonId: 'host',
      hostDeviceId: 'host-device',
    );
    // Peer offer deviceId is a different namespace until explicitly registered.
    expect(session.scopesForRegisteredDevice('peer-os-device'), isNull);
  });

  test('scopesForRegisteredDevice returns scopes only for registered devices',
      () {
    final session = PlaySession.crew(
      id: 'crew-1',
      namespace: Namespace('studio', 'local', 'play'),
      hostPersonId: 'host',
      hostDeviceId: 'host-device',
    );
    session.addPerson(id: 'ben', label: 'Ben');
    session.addDevice(
      id: 'peer-os-device',
      personId: 'ben',
      kind: DeviceKind.privateClient,
      scopes: {TrustScope.public, TrustScope.crewConfidential},
    );
    expect(
      session.scopesForRegisteredDevice('peer-os-device'),
      {'public', 'crew.confidential'},
    );
    expect(
      session.scopesForRegisteredDevice('host-device'),
      {'public', 'crew.confidential'},
    );
  });
}
