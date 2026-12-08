import 'package:studio_voice/studio_voice.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

void main() {
  const splitter = SentenceSplitter();

  test('L0607 SentenceSplitter splits Chinese period', () {
    final plan = splitter.split(id: 'd1', text: '你好。世界。');
    expect(plan.sentences.length, greaterThanOrEqualTo(2));
  });

  test('L0607 SentenceSplitter rejects empty', () {
    expect(() => splitter.split(id: 'd1', text: '  '), throwsA(isA<StudioException>()));
  });

  test('L0607 SentenceSplitter rejects non-positive speed', () {
    expect(() => splitter.split(id: 'd1', text: 'hi', speed: 0), throwsA(isA<StudioException>()));
  });

  test('L0607 SentenceSplitter duration scales with speed', () {
    final slow = splitter.split(id: 'a', text: 'Hello world.', speed: 0.5);
    final fast = splitter.split(id: 'b', text: 'Hello world.', speed: 2.0);
    final slowMs = slow.sentences.fold<int>(0, (s, x) => s + x.durationMs);
    final fastMs = fast.sentences.fold<int>(0, (s, x) => s + x.durationMs);
    expect(slowMs, greaterThan(fastMs));
  });

  test('L0607 SentenceSplitter assigns stable ids', () {
    final plan = splitter.split(id: 'dialog', text: 'One. Two!');
    expect(plan.id, 'dialog');
    expect(plan.sentences.first.id, isNotEmpty);
  });
}
