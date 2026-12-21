import '../models/vector.dart';
import 'geometry.dart';

bool canActAsClipMask(VectorObject obj) =>
    obj is RectObject ||
    obj is EllipseObject ||
    obj is PolygonObject ||
    obj is ButtonObject ||
    obj is TextObject ||
    obj is PathObject;

bool wouldCreateClipCycle(List<VectorObject> objects, String childId, String candidateParentId) {
  if (childId == candidateParentId) return true;
  final byId = {for (final o in objects) o.id: o};
  String? currId = candidateParentId;
  final visited = <String>{};
  while (currId != null) {
    if (currId == childId) return true;
    if (visited.contains(currId)) return true;
    visited.add(currId);
    currId = byId[currId]?.clipParentId;
  }
  return false;
}

VectorObject? getValidClipParent(List<VectorObject> objects, VectorObject obj) {
  final parentId = obj.clipParentId;
  if (parentId == null) return null;
  final parent = objects.where((o) => o.id == parentId).firstOrNull;
  if (parent == null) return null;
  if (parent.layerId != obj.layerId) return null;
  if (!canActAsClipMask(parent)) return null;
  if (wouldCreateClipCycle(objects, obj.id, parent.id)) return null;
  return parent;
}

List<VectorObject> getClipDescendants(List<VectorObject> objects, String parentId) {
  final parent = objects.where((o) => o.id == parentId).firstOrNull;
  if (parent == null) return [];
  final result = <VectorObject>[];
  final queue = <String>[parentId];
  final seen = <String>{parentId};
  while (queue.isNotEmpty) {
    final curr = queue.removeAt(0);
    for (final obj in objects) {
      if (!seen.contains(obj.id) &&
          obj.layerId == parent.layerId &&
          obj.clipParentId == curr) {
        seen.add(obj.id);
        result.add(obj);
        queue.add(obj.id);
      }
    }
  }
  return result;
}

bool isPointInsideClipAncestors(List<VectorObject> objects, VectorObject obj, Point pt) {
  VectorObject? curr = obj;
  final seen = <String>{obj.id};
  while (curr != null) {
    final parent = getValidClipParent(objects, curr);
    if (parent == null) break;
    if (seen.contains(parent.id)) break;
    seen.add(parent.id);
    final filledMask = parent.copyBase(
      style: parent.style.copyWith(fillEnabled: true, strokeEnabled: false),
    );
    if (!hitTestObject(filledMask, pt, hitTolerance: 2)) return false;
    curr = parent;
  }
  return true;
}

bool wouldCreateGroupCycle(List<VectorObject> objects, String childId, String candidateGroupId) {
  if (childId == candidateGroupId) return true;
  final byId = {for (final o in objects) o.id: o};
  String? currId = candidateGroupId;
  final visited = <String>{};
  while (currId != null) {
    if (currId == childId) return true;
    if (visited.contains(currId)) return true;
    visited.add(currId);
    currId = byId[currId]?.groupParentId;
  }
  return false;
}

GroupObject? getValidGroupParent(List<VectorObject> objects, VectorObject obj) {
  final parentId = obj.groupParentId;
  if (parentId == null) return null;
  final parent = objects.where((o) => o.id == parentId).firstOrNull;
  if (parent is! GroupObject) return null;
  if (parent.layerId != obj.layerId) return null;
  if (wouldCreateGroupCycle(objects, obj.id, parent.id)) return null;
  return parent;
}

VectorObject? getHierarchyParent(List<VectorObject> objects, VectorObject obj) =>
    getValidClipParent(objects, obj) ?? getValidGroupParent(objects, obj);

List<VectorObject> getGroupMembers(List<VectorObject> objects, String groupId) {
  final group = objects
      .where((o) => o.id == groupId && o is GroupObject)
      .firstOrNull;
  if (group == null) return [];
  final result = <VectorObject>[];
  final queue = <String>[groupId];
  final seen = <String>{groupId};
  while (queue.isNotEmpty) {
    final curr = queue.removeAt(0);
    for (final obj in objects) {
      if (!seen.contains(obj.id) &&
          obj.layerId == group.layerId &&
          obj.groupParentId == curr) {
        seen.add(obj.id);
        result.add(obj);
        if (obj is GroupObject) queue.add(obj.id);
      }
    }
  }
  return result;
}

List<VectorObject> getGroupAndClipDescendants(List<VectorObject> objects, String rootId) {
  final root = objects.where((o) => o.id == rootId).firstOrNull;
  if (root == null) return [];
  final result = <VectorObject>[];
  final queue = <String>[rootId];
  final seen = <String>{rootId};
  while (queue.isNotEmpty) {
    final curr = queue.removeAt(0);
    for (final obj in objects) {
      if (!seen.contains(obj.id) &&
          obj.layerId == root.layerId &&
          (obj.groupParentId == curr || obj.clipParentId == curr)) {
        seen.add(obj.id);
        result.add(obj);
        queue.add(obj.id);
      }
    }
  }
  return result;
}

BoundingBox getEffectiveObjectBounds(VectorObject obj, List<VectorObject> allObjects) {
  if (obj is TextObject && obj.followPathId != null) {
    final target =
        allObjects.where((o) => o.id == obj.followPathId).firstOrNull;
    if (target != null) return getEffectiveObjectBounds(target, allObjects);
  }
  if (obj is! GroupObject) return getObjectBounds(obj);
  final descendants = getGroupMembers(allObjects, obj.id)
      .where((d) => d is! GroupObject)
      .toList();
  if (descendants.isEmpty) return const BoundingBox(0, 0, 1, 1);
  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = -double.infinity;
  var maxY = -double.infinity;
  for (final child in descendants) {
    final b = getObjectBounds(child);
    if (b.x < minX) minX = b.x;
    if (b.y < minY) minY = b.y;
    if (b.right > maxX) maxX = b.right;
    if (b.bottom > maxY) maxY = b.bottom;
  }
  return BoundingBox(minX, minY, (maxX - minX) < 1 ? 1 : maxX - minX,
      (maxY - minY) < 1 ? 1 : maxY - minY);
}

bool hitTestEffectiveObject(
  VectorObject obj,
  List<VectorObject> allObjects,
  Point pt,
  double tol,
) {
  if (obj is TextObject && obj.followPathId != null) {
    final target =
        allObjects.where((o) => o.id == obj.followPathId).firstOrNull;
    if (target == null) return false;
    return hitTestEffectiveObject(target, allObjects, pt, tol);
  }
  if (obj is! GroupObject) return hitTestObject(obj, pt, hitTolerance: tol);
  final layerObjs = allObjects.where((o) => o.layerId == obj.layerId).toList();
  final members = getGroupMembers(layerObjs, obj.id);
  for (var i = members.length - 1; i >= 0; i--) {
    final m = members[i];
    if (!m.visible || m is GroupObject) continue;
    if (hitTestObject(m, pt, hitTolerance: tol) &&
        isPointInsideClipAncestors(layerObjs, m, pt)) {
      return true;
    }
  }
  return false;
}

bool canGroupObjects(List<VectorObject> selectedObjects) {
  if (selectedObjects.length < 2) return false;
  final firstLayerId = selectedObjects[0].layerId;
  if (!selectedObjects.every((o) => o.layerId == firstLayerId && !o.locked)) {
    return false;
  }
  final selectedIds = selectedObjects.map((o) => o.id).toSet();
  final roots = selectedObjects.where((o) {
    String? curr = o.groupParentId;
    while (curr != null) {
      if (selectedIds.contains(curr)) return false;
      final parent = selectedObjects.where((x) => x.id == curr).firstOrNull;
      curr = parent?.groupParentId;
    }
    return true;
  }).toList();
  return roots.length >= 2;
}

bool canUngroupObjects(List<VectorObject> selectedObjects) =>
    selectedObjects.any((o) => o is GroupObject && !o.locked);

String? getHierarchyParentId(List<VectorObject> objects, VectorObject obj) =>
    getValidClipParent(objects, obj)?.id ?? getValidGroupParent(objects, obj)?.id;
