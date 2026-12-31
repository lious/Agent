import 'package:studio_contracts/studio_contracts.dart' as contracts;
import 'package:studio_document/studio_document.dart' as doc;

/// Collects the root session clip IDs plus every clip in sequences reachable
/// from the document root. Linked groups do not extend this traversal.
Set<String> collectReachableDocumentClipIds(
  Map<String, dynamic>? nleDocument,
  Iterable<String> rootClipIds,
) {
  final result = <String>{...rootClipIds};
  if (nleDocument == null) return result;
  final sequences = nleDocument['sequences'];
  if (sequences is! List || sequences.isEmpty) return result;

  final rootId = nleDocument['rootSequenceId'];
  Map? root;
  for (final sequence in sequences) {
    if (sequence is Map && (rootId == null || sequence['id'] == rootId)) {
      root = sequence;
      break;
    }
  }
  root ??= sequences.first is Map ? sequences.first as Map : null;
  if (root == null) return result;

  Iterable<Map> itemsOf(Map sequence) sync* {
    final tracks = sequence['tracks'];
    if (tracks is! List) return;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is Map) yield item;
      }
    }
  }

  String? childSequenceId(Map item) {
    final source = item['source'];
    if (source is Map &&
        source['kind'] == 'sequence' &&
        source['id'] is String) {
      return source['id'] as String;
    }
    return null;
  }

  if (!itemsOf(root).any((item) => childSequenceId(item) != null)) {
    return result;
  }

  final byId = <String, Map>{};
  for (final sequence in sequences) {
    if (sequence is Map) {
      final id = sequence['id'];
      if (id is String && id.isNotEmpty) {
        byId.putIfAbsent(id, () => sequence);
      }
    }
  }

  final activePath = <String>{};
  final maxVisitedDepthBySeqId = <String, int>{};
  final actualRootId = root['id'];
  if (actualRootId is String && actualRootId.isNotEmpty) {
    activePath.add(actualRootId);
  }

  late void Function(Map sequence, int depth) walk;

  void visitChildren(Map sequence, int depth) {
    for (final item in itemsOf(sequence)) {
      final childId = childSequenceId(item);
      if (childId == null) continue;
      if (activePath.contains(childId)) {
        throw contracts.StudioException(doc.nestCycle, childId);
      }
      final childDepth = depth + 1;
      if (childDepth > doc.NestResolver.maxDepth) {
        throw contracts.StudioException(doc.nestDepth, childId);
      }
      final child = byId[childId];
      // Missing sequences remain the responsibility of document/projection
      // validation; do not synthesize content for them.
      if (child == null) continue;
      final previous = maxVisitedDepthBySeqId[childId];
      if (previous != null && childDepth <= previous) continue;
      maxVisitedDepthBySeqId[childId] = childDepth;
      activePath.add(childId);
      try {
        walk(child, childDepth);
      } finally {
        activePath.remove(childId);
      }
    }
  }

  walk = (Map sequence, int depth) {
    for (final item in itemsOf(sequence)) {
      final id = item['id'];
      if (id is String && id.isNotEmpty) result.add(id);
    }
    visitChildren(sequence, depth);
  };

  visitChildren(root, 1);
  return result;
}
