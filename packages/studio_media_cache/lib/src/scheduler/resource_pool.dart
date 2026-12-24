/// Resource concurrency slots and per-clip write locks for background tasks.
/// Web-safe: this library does not import the dart IO library.
library;

import 'media_job_priority.dart';
import 'scheduler_exceptions.dart';

/// Named resource pools used to enforce cross-feature mutual exclusion.
enum TaskResourceSlot {
  playbackExclusive,
  cpuDecodeEncode,
  gpuOrNeural,
  diskIo,
  exportExclusive;

  String get wireName => name;

  static TaskResourceSlot fromWire(String raw) {
    for (final value in TaskResourceSlot.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Unknown TaskResourceSlot: $raw',
    );
  }
}

/// Configurable capacities for [ResourcePool].
final class ResourcePoolConfig {
  const ResourcePoolConfig({
    this.cpuDecodeEncodeCapacity = 2,
    this.cpuDecodeEncodeDuringExport = 1,
    this.gpuOrNeuralCapacity = 1,
    this.diskIoCapacity = 2,
    this.exportExclusiveCapacity = 1,
    this.pauseLowPriorityDuringExport = true,
  });

  static const defaults = ResourcePoolConfig();

  final int cpuDecodeEncodeCapacity;
  final int cpuDecodeEncodeDuringExport;
  final int gpuOrNeuralCapacity;
  final int diskIoCapacity;
  final int exportExclusiveCapacity;
  final bool pauseLowPriorityDuringExport;

  int capacityFor(TaskResourceSlot slot, {required bool exportActive}) {
    return switch (slot) {
      TaskResourceSlot.playbackExclusive => 1,
      TaskResourceSlot.cpuDecodeEncode =>
        exportActive ? cpuDecodeEncodeDuringExport : cpuDecodeEncodeCapacity,
      TaskResourceSlot.gpuOrNeural => gpuOrNeuralCapacity,
      TaskResourceSlot.diskIo => diskIoCapacity,
      TaskResourceSlot.exportExclusive => exportExclusiveCapacity,
    };
  }
}

/// Result of checking whether a job can acquire its required slots and locks.
final class ResourceAcquireCheck {
  const ResourceAcquireCheck.allowed()
      : allowed = true,
        blockedReason = null;

  const ResourceAcquireCheck.blocked(this.blockedReason) : allowed = false;

  final bool allowed;
  final String? blockedReason;
}

/// Tracks active resource slots and per-clip / per-range write locks.
final class ResourcePool {
  ResourcePool({ResourcePoolConfig? config})
      : config = config ?? ResourcePoolConfig.defaults;

  final ResourcePoolConfig config;
  final Map<String, Set<TaskResourceSlot>> _jobSlots = {};
  final Map<String, Set<String>> _jobWriteLocks = {};
  final Map<TaskResourceSlot, int> _slotUsage = {
    for (final slot in TaskResourceSlot.values) slot: 0,
  };
  final Set<String> _activeWriteLocks = {};

  bool get isExportActive =>
      (_slotUsage[TaskResourceSlot.exportExclusive] ?? 0) > 0;

  int inUseCount(TaskResourceSlot slot) => _slotUsage[slot] ?? 0;

  void reset() {
    _jobSlots.clear();
    _jobWriteLocks.clear();
    for (final slot in TaskResourceSlot.values) {
      _slotUsage[slot] = 0;
    }
    _activeWriteLocks.clear();
  }

  /// Check whether a job with [slots] and [writeLocks] can run right now.
  ResourceAcquireCheck canAcquire({
    required Set<TaskResourceSlot> slots,
    required Set<String> writeLocks,
    required MediaJobPriority priority,
    bool isExportJob = false,
  }) {
    if (isExportActive &&
        !isExportJob &&
        config.pauseLowPriorityDuringExport &&
        (priority == MediaJobPriority.projectBackgroundProxy ||
            priority == MediaJobPriority.remotePrerender)) {
      return const ResourceAcquireCheck.blocked('EXPORT_ACTIVE_DEGRADED');
    }

    final exportActiveNow =
        isExportActive || slots.contains(TaskResourceSlot.exportExclusive);

    final sortedLocks = writeLocks.toList()..sort();
    for (final lock in sortedLocks) {
      if (_activeWriteLocks.contains(lock)) {
        return ResourceAcquireCheck.blocked('WRITE_LOCK_BUSY:$lock');
      }
    }

    final sortedSlots = slots.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    for (final slot in sortedSlots) {
      final used = _slotUsage[slot] ?? 0;
      final cap = config.capacityFor(slot, exportActive: exportActiveNow);
      if (used >= cap) {
        return ResourceAcquireCheck.blocked('RESOURCE_BUSY:${slot.wireName}');
      }
    }

    return const ResourceAcquireCheck.allowed();
  }

  void acquire(
    String jobId, {
    required Set<TaskResourceSlot> slots,
    required Set<String> writeLocks,
  }) {
    release(jobId);
    final slotCopy = Set<TaskResourceSlot>.unmodifiable(slots);
    final lockCopy = Set<String>.unmodifiable(writeLocks);
    _jobSlots[jobId] = slotCopy;
    _jobWriteLocks[jobId] = lockCopy;
    for (final slot in slotCopy) {
      _slotUsage[slot] = (_slotUsage[slot] ?? 0) + 1;
    }
    _activeWriteLocks.addAll(lockCopy);
  }

  void release(String jobId) {
    final slots = _jobSlots.remove(jobId);
    if (slots != null) {
      for (final slot in slots) {
        final next = (_slotUsage[slot] ?? 0) - 1;
        _slotUsage[slot] = next < 0 ? 0 : next;
      }
    }
    final locks = _jobWriteLocks.remove(jobId);
    if (locks != null) {
      _activeWriteLocks.removeAll(locks);
    }
  }
}
