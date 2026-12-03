import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

void main() {
  const planner = ModelCacheEvictionPlanner();

  DateTime utc(int seconds) =>
      DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

  InstalledModelEntry entry(
    String id,
    int size, {
    required int usedAt,
    bool pinned = false,
    bool inUse = false,
  }) {
    return InstalledModelEntry(
      modelId: id,
      sizeBytes: size,
      lastUsedAt: utc(usedAt),
      pinned: pinned,
      inUse: inUse,
    );
  }

  test('allows a download that already fits the budget', () {
    final plan = planner.plan(
      maxBudgetBytes: 1000,
      installed: [entry('a', 200, usedAt: 1)],
      incomingSizeBytes: 300,
    );
    expect(plan.canProceed, isTrue);
    expect(plan.code.wireCode, 'OK');
    expect(plan.evictModelIds, isEmpty);
    expect(plan.freedBytes, 0);
    expect(plan.currentUsageBytes, 200);
    expect(plan.projectedUsageBytes, 500);
    expect(plan.shortfallBytes, 0);
  });

  test('evicts in LRU order and breaks ties by model id', () {
    final plan = planner.plan(
      maxBudgetBytes: 500,
      installed: [
        entry('zeta', 150, usedAt: 10),
        entry('alpha', 150, usedAt: 10),
        entry('mid', 150, usedAt: 5),
        entry('fresh', 150, usedAt: 20),
      ],
      incomingSizeBytes: 200,
    );
    // current=600 + 200 = 800, need to free 300. Oldest is mid (t=5),
    // then alpha and zeta share t=10 with alpha first.
    expect(plan.canProceed, isTrue);
    expect(plan.evictModelIds, ['mid', 'alpha']);
    expect(plan.freedBytes, 300);
    expect(plan.projectedUsageBytes, 500);
    expect(plan.shortfallBytes, 0);
    expect(plan.reasonEn, contains('LRU'));
  });

  test('never evicts pinned or in-use models', () {
    final plan = planner.plan(
      maxBudgetBytes: 400,
      installed: [
        entry('old-pinned', 200, usedAt: 1, pinned: true),
        entry('old-in-use', 200, usedAt: 2, inUse: true),
        entry('old-free', 200, usedAt: 3),
      ],
      incomingSizeBytes: 200,
    );
    // current=600 + 200 = 800. Only old-free is evictable (200).
    // After evicting it, 400+200=600 > 400, shortfall=200.
    expect(plan.canProceed, isFalse);
    expect(plan.code.wireCode, 'INSUFFICIENT_BUDGET');
    expect(plan.evictModelIds, isEmpty);
    expect(plan.freedBytes, 0);
    expect(plan.projectedUsageBytes, 600);
    expect(plan.shortfallBytes, 200);
    expect(plan.reasonZh, contains('固定'));
    expect(plan.reasonEn, contains('pinned'));
    expect(plan.reasonEn, contains('in-use'));
  });

  test('computes an exact shortfall when evictable space is not enough', () {
    final plan = planner.plan(
      maxBudgetBytes: 100,
      installed: [
        entry('pinned', 50, usedAt: 1, pinned: true),
        entry('free', 40, usedAt: 2),
      ],
      incomingSizeBytes: 70,
    );
    // After evicting free: usage=50 + 70 = 120, shortfall=20.
    expect(plan.canProceed, isFalse);
    expect(plan.shortfallBytes, 20);
    expect(plan.evictModelIds, isEmpty);
  });

  test('does not recount an already installed incoming model', () {
    final plan = planner.plan(
      maxBudgetBytes: 100,
      installed: [entry('already', 80, usedAt: 1)],
      incomingSizeBytes: 80,
      incomingModelId: 'already',
    );
    expect(plan.canProceed, isTrue);
    expect(plan.code.wireCode, 'ALREADY_INSTALLED');
    expect(plan.evictModelIds, isEmpty);
    expect(plan.projectedUsageBytes, 80);
    expect(plan.shortfallBytes, 0);
  });

  test('rejects invalid budgets, sizes and duplicate installed ids', () {
    expect(
      planner.plan(
        maxBudgetBytes: 0,
        installed: const [],
        incomingSizeBytes: 10,
      ).code.wireCode,
      'INVALID_ARGUMENT',
    );
    expect(
      planner.plan(
        maxBudgetBytes: 100,
        installed: const [],
        incomingSizeBytes: -1,
      ).canProceed,
      isFalse,
    );
    expect(
      planner.plan(
        maxBudgetBytes: 100,
        installed: [
          entry('dup', 10, usedAt: 1),
          entry('dup', 10, usedAt: 2),
        ],
        incomingSizeBytes: 10,
      ).code.wireCode,
      'INVALID_ARGUMENT',
    );
  });

  test('evicts only the minimum LRU prefix that makes the download fit', () {
    final plan = planner.plan(
      maxBudgetBytes: 100,
      installed: [
        entry('oldest', 30, usedAt: 1),
        entry('middle', 30, usedAt: 2),
        entry('newest', 30, usedAt: 3),
      ],
      incomingSizeBytes: 40,
    );
    // current=90 + 40 = 130, need 30. Only the oldest is required.
    expect(plan.canProceed, isTrue);
    expect(plan.evictModelIds, ['oldest']);
    expect(plan.freedBytes, 30);
    expect(plan.projectedUsageBytes, 100);
  });
}
