import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_harness/studio_harness.dart';

/// Durable worker-local pending-result outbox. Not a coordinator receipt and
/// not a transfer of authority. Reopen of the same directory is the reconnect
/// path; records are only removed after a successful finish acknowledgement.
final class FilePendingResultOutbox {
  FilePendingResultOutbox(this.directory) {
    Directory(directory).createSync(recursive: true);
  }
  final String directory;
  static const _limit = 32;

  File _file(String key) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(key)) {
      throw const StudioException('HARNESS_HASH');
    }
    return File('$directory/$key.json');
  }

  void put(Map<String, dynamic> record) {
    final key = pendingResultKey(record);
    final existing = Directory(directory)
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'));
    if (existing.length >= _limit && !_file(key).existsSync()) {
      throw const StudioException('PENDING_RESULT_QUOTA');
    }
    final tmp = File('$directory/$key.json.tmp');
    tmp.writeAsStringSync(jsonEncode(record));
    tmp.renameSync(_file(key).path);
  }

  List<Map<String, dynamic>> pending() {
    final dir = Directory(directory);
    if (!dir.existsSync()) return const [];
    final records = <Map<String, dynamic>>[];
    for (final entity in dir.listSync()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      final name = entity.uri.pathSegments.last;
      if (name.endsWith('.tmp')) continue;
      final record =
          jsonDecode(entity.readAsStringSync()) as Map<String, dynamic>;
      if (pendingResultKey(record) != name.substring(0, name.length - 5)) {
        throw const StudioException('PENDING_RESULT_INTEGRITY');
      }
      records.add(record);
    }
    records.sort(
      (a, b) =>
          (a['operationId'] as String).compareTo(b['operationId'] as String),
    );
    return records;
  }

  void acknowledge(String key) {
    final file = _file(key);
    if (file.existsSync()) file.deleteSync();
  }
}

/// Deliver one pending finish. Acknowledgement happens only after send
/// succeeds, so a failed reconnect cannot silently drop the result.
Future<Map<String, dynamic>> deliverFilePendingResult(
  FilePendingResultOutbox outbox,
  Map<String, dynamic> record,
  Future<Map<String, dynamic>> Function(Map<String, dynamic> request) send,
) async {
  final key = pendingResultKey(record);
  final response = await send(pendingResultFinishRequest(record));
  outbox.acknowledge(key);
  return response;
}
