import 'package:studio_agent/agent_journal.dart';
import 'package:studio_agent/agent_scheduler.dart';
import 'package:studio_agent/capability_table.dart';
import 'package:studio_agent/message_protocol.dart';
import 'package:studio_agent/tool_registry.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

void main() {
  test('L0607 ManualClock elapse advances time', () {
    final c = ManualClock(DateTime.utc(2026, 1, 1));
    final a = c.value;
    c.elapse(const Duration(seconds: 2));
    expect(c.value.isAfter(a), isTrue);
  });

  test('L0607 ToolRegistry rejects forbidden shell tool', () {
    final r = ToolRegistry();
    expect(
      () => r.register(
        RegisteredTool(
          name: 'shell',
          sideEffect: ToolSideEffect.none,
          arguments: const [],
          handler: (_) async => {},
        ),
      ),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0607 AgentJournal omits reasoning payload', () {
    final j = AgentJournal();
    j.append(
      id: 'e1',
      kind: 'reasoning',
      commandId: 'c1',
      payload: {'reasoning': 'secret', 'ok': true},
      at: DateTime.utc(2026, 1, 1),
    );
    expect(j.persistsReasoning, isFalse);
    expect(j.entries.single.kind, 'reasoningOmitted');
    expect(j.entries.single.payload.containsKey('reasoning'), isFalse);
  });

  test('L0607 MessageLog accept dedupes by id', () {
    final log = MessageLog();
    final m = AgentMessage(
      id: 'm1',
      sessionId: 's1',
      turnId: 't1',
      role: MessageRole.user,
      body: 'hello',
    );
    expect(log.accept(m), isTrue);
    expect(log.accept(m), isFalse);
  });

  test('L0607 AgentCapabilityTable byId throws for missing', () {
    final t = AgentCapabilityTable([
      AgentCapability(
        id: 'cap1',
        title: 'One',
        status: CapabilityStatus.planned,
        notes: 'n',
      ),
    ]);
    expect(t.byId('cap1').title, 'One');
    expect(() => t.byId('missing'), throwsA(isA<StudioException>()));
  });
}
