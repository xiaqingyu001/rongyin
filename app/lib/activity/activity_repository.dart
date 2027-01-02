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
