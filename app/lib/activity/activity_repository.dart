import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'activity_event.dart';

class ActivityRepository {
  ActivityRepository({SharedPreferences? preferences}) : _preferences = preferences;

  static const storageKey = 'rongyin.activity.local_drafts.v1';

  // SharedPreferences has no atomic read-modify-write operation. Serialize
  // mutations across repository instances so quick saves/deletes cannot
  // overwrite one another with stale snapshots.
  static Future<void> _writeQueue = Future<void>.value();

  SharedPreferences? _preferences;

  Future<SharedPreferences> get _store async =>
      _preferences ??= await SharedPreferences.getInstance();

  Future<T> _serializeWrite<T>(Future<T> Function() operation) async {
    final previous = _writeQueue;
    final completer = Completer<void>();
    _writeQueue = completer.future;
    await previous;
    try {
      return await operation();
    } finally {
      completer.complete();
    }
  }

  Future<List<ActivityEvent>> loadDrafts() async {
    final store = await _store;
    final raw = store.getString(storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final events = <ActivityEvent>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        try {
          final map = Map<String, Object?>.from(item);
          final event = ActivityEvent.fromJson(map);
          if (event.status == ActivityEventStatus.draft) events.add(event);
        } catch (_) {
          // Ignore one malformed draft without losing the remaining drafts.
        }
      }
      return List.unmodifiable(events);
    } catch (_) {
      // Keep the original preference untouched for possible manual recovery.
      return const [];
    }
  }

  /// Returns a portable JSON backup. Exported records remain drafts;
  /// importing them never publishes an event or submits it for review.
  Future<String> exportDraftsJson() async {
    final drafts = await loadDrafts();
    return const JsonEncoder.withIndent('  ').convert({
      'schema': 'rongyin.activity-drafts',
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'drafts': drafts.map((event) => event.toJson()).toList(),
    });
  }

  /// Merges a previously exported backup into local drafts by event ID.
  /// Returns the number of imported or replaced records.
  Future<int> importDraftsJson(String source) async {
    if (source.length > 8 * 1024 * 1024) {
      throw const FormatException('活动备份文件过大（最大 8 MB）。');
    }

    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('活动备份格式不正确。');
    }
    if (decoded['schema'] != 'rongyin.activity-drafts' ||
        decoded['schemaVersion'] != 1 ||
        decoded['drafts'] is! List) {
      throw const FormatException('不支持此活动备份版本。');
    }

    final incoming = <ActivityEvent>[];
    for (final item in decoded['drafts'] as List) {
      if (item is! Map) continue;
      try {
        final event = ActivityEvent.fromJson(Map<String, Object?>.from(item));
        if (event.status == ActivityEventStatus.draft &&
            event.id.trim().isNotEmpty &&
            event.title.trim().isNotEmpty) {
          incoming.add(event);
        }
      } catch (_) {
        // Skip an invalid record without discarding valid records.
      }
    }

    if (incoming.isEmpty) return 0;

    return _serializeWrite(() async {
      final existing = await loadDrafts();
      final merged = <String, ActivityEvent>{
        for (final event in existing) event.id: event,
      };
      for (final event in incoming) {
        merged[event.id] = event;
      }
      final store = await _store;
      final success = await store.setString(
        storageKey,
        jsonEncode(merged.values.map((event) => event.toJson()).toList()),
      );
      if (!success) throw StateError('导入活动备份失败，请检查设备存储空间。');
      return incoming.length;
    });
  }

  Future<void> saveDraft(ActivityEvent event) async {
    if (event.status != ActivityEventStatus.draft) {
      throw ArgumentError.value(
        event.status,
        'event.status',
        'Only drafts can be stored locally.',
      );
    }
    await _serializeWrite(() async {
      final drafts = await loadDrafts();
      final updated = [
        for (final item in drafts)
          if (item.id != event.id) item,
        event,
      ];
      final store = await _store;
      final success = await store.setString(
        storageKey,
        jsonEncode(updated.map((item) => item.toJson()).toList()),
      );
      if (!success) throw StateError('本地活动草稿保存失败');
    });
  }

  Future<void> deleteDraft(String id) async {
    await _serializeWrite(() async {
      final drafts = await loadDrafts();
      final store = await _store;
      final success = await store.setString(
        storageKey,
        jsonEncode(
          drafts.where((item) => item.id != id).map((item) => item.toJson()).toList(),
        ),
      );
      if (!success) throw StateError('本地活动草稿删除失败');
    });
  }
}
