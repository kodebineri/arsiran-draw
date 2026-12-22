import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/vector.dart';

class ProjectStore {
  List<SavedProject>? _memoryFallback;

  Future<File?> _storageFile() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File(p.join(dir.path, 'arsiran_projects.json'));
    } catch (_) {
      return null;
    }
  }

  Future<List<SavedProject>> loadSavedProjects() async {
    try {
      final file = await _storageFile();
      if (file == null) return _memoryFallback ?? [];
      if (!await file.exists()) return [];
      final raw = await file.readAsString();
      final parsed = jsonDecode(raw);
      if (parsed is! List) return [];
      final valid = <SavedProject>[];
      for (final item in parsed) {
        try {
          final project = SavedProject.fromJson(
            Map<String, dynamic>.from(item as Map),
          );
          if (project.id.isNotEmpty && project.doc.layers.isNotEmpty) {
            valid.add(project);
          }
        } catch (_) {
          // Ignore malformed entries.
        }
      }
      valid.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return valid;
    } catch (_) {
      return _memoryFallback ?? [];
    }
  }

  Future<void> persistSavedProjects(List<SavedProject> projects) async {
    _memoryFallback = List<SavedProject>.from(projects);
    try {
      final file = await _storageFile();
      if (file == null) return;
      await file.parent.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(
        jsonEncode(projects.map((p) => p.toJson()).toList()),
        flush: true,
      );
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
    } catch (_) {
      // Keep the in-memory copy when storage is unavailable.
    }
  }
}

List<SavedProject> upsertSavedProject(
  List<SavedProject> projects,
  VectorDocument doc,
) {
  final now = DateTime.now().millisecondsSinceEpoch;
  final normalizedDoc = doc.id.isEmpty ? doc.copyWith(id: 'doc_$now') : doc;
  final existingIndex = projects.indexWhere((p) => p.id == normalizedDoc.id);
  final SavedProject updated;
  if (existingIndex >= 0) {
    updated = projects[existingIndex].copyWith(
      doc: normalizedDoc,
      updatedAt: now,
    );
  } else {
    updated = SavedProject(
      id: normalizedDoc.id,
      doc: normalizedDoc,
      createdAt: now,
      updatedAt: now,
    );
  }
  final next = [
    updated,
    ...projects.where((p) => p.id != normalizedDoc.id),
  ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return next;
}

String formatRelativeTime(int timestamp) {
  final diffSec = ((DateTime.now().millisecondsSinceEpoch - timestamp) / 1000)
      .floor()
      .clamp(0, 1 << 31);
  if (diffSec < 45) return 'Just now';
  final diffMin = diffSec ~/ 60;
  if (diffMin < 60) return '${diffMin}m ago';
  final diffHr = diffMin ~/ 60;
  if (diffHr < 24) return '${diffHr}h ago';
  final diffDay = diffHr ~/ 24;
  if (diffDay < 7) return '${diffDay}d ago';
  final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}';
}
