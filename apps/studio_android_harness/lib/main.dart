import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_harness/builtin_compute.dart';
import 'package:studio_harness/studio_harness.dart';

import 'loopback_client.dart';

void main() => runApp(const AndroidHarnessApp());

class AndroidHarnessApp extends StatefulWidget {
  const AndroidHarnessApp({
    super.key,
    this.host = '127.0.0.1',
    this.port = loopbackComputeDefaultPort,
  });

  final String host;
  final int port;

  @override
  State<AndroidHarnessApp> createState() => _AndroidHarnessState();
}

class _AndroidHarnessState extends State<AndroidHarnessApp> {
  static const _payload = {'title': 'android-harness'};
  late final String _localHash;
  String _loopbackStatus = 'idle';
  String _loopbackHash = '';
  String _probeClaim = loopbackPhysicalE2eUnclaimed;

  @override
  void initState() {
    super.initState();
    final result = BuiltinCompute.execute(
      BuiltinCompute.pin('core.digest-json'),
      {'payload': _payload},
    );
    _localHash = result['sha256']! as String;
  }

  Future<void> _pingLoopback() async {
    setState(() {
      _loopbackStatus = 'running';
      _loopbackHash = '';
    });
    try {
      final probe = await sendLoopbackRequest(
        loopbackProbeRequest(),
        host: widget.host,
        port: widget.port,
      );
      requireLoopbackOk(probe, 'probe');
      final compute = await sendLoopbackRequest(
        loopbackComputeRequest(
          handlerId: 'core.digest-json',
          input: {'payload': _payload},
        ),
        host: widget.host,
        port: widget.port,
      );
      requireLoopbackOk(compute, 'compute');
      final hash = (compute['result'] as Map)['sha256'] as String;
      if (hash != _localHash || hash != harnessHash(_payload)) {
        throw const StudioException('LOOPBACK_HASH_MISMATCH');
      }
      if (!mounted) return;
      setState(() {
        _loopbackStatus = 'ok';
        _loopbackHash = hash;
        _probeClaim = probe['physicalE2e'] as String;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loopbackStatus = 'error:${error.runtimeType}';
        _loopbackHash = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Same-box Android loopback harness. Not physical E2E, not XD-010.',
            ),
            Text('local-hash: $_localHash', key: const Key('local-hash')),
            Text(
              'loopback-status: $_loopbackStatus',
              key: const Key('loopback-status'),
            ),
            Text(
              'loopback-hash: $_loopbackHash',
              key: const Key('loopback-hash'),
            ),
            Text(
              'physical-e2e-claim: $_probeClaim',
              key: const Key('physical-e2e-claim'),
            ),
            ElevatedButton(
              key: const Key('ping-loopback'),
              onPressed: _loopbackStatus == 'running' ? null : _pingLoopback,
              child: const Text('Ping loopback'),
            ),
          ],
        ),
      ),
    );
  }
}
