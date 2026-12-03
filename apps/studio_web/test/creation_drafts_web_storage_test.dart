import 'package:flutter_test/flutter_test.dart';

import 'package:studio_web/creation_drafts_web_storage.dart';

void main() {
  test('injectable browser storage survives adapter recreation', () async {
    final values = <String, String>{};
    WebCreationDraftsStorage adapter() => WebCreationDraftsStorage(
      getItem: (k) => values[k],
      setItem: (k, v) => values[k] = v,
    );
    expect(await adapter().read(), isNull);
    await adapter().write('{"schema":1,"drafts":[]}');
    expect(await adapter().read(), '{"schema":1,"drafts":[]}');
  });
}
