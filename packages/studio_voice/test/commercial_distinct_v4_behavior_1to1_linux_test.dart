/// ADR 0608 — v4 1:1 BEHAVIOR coverage.
import 'package:studio_voice/studio_voice.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_voice.SentenceSplitter distinct product assert', () {
    final p = const SentenceSplitter().split(id: 'd1', text: 'Hi. Bye.');
    expect(p.sentences.length, greaterThanOrEqualTo(2));
  });

}
