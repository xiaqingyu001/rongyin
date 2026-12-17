import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

enum RongbaoMemoryCategory {
  preference('偏好'), project('项目'), profile('基本信息');
  const RongbaoMemoryCategory(this.label);
  final String label;
}

class RongbaoMemoryItem {
  const RongbaoMemoryItem({required this.id, required this.category, required this.content, required this.createdAt, required this.updatedAt});
  final String id;
  final RongbaoMemoryCategory category;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {'id': id, 'category': category.name, 'content': content, 'createdAt': createdAt.toIso8601String(), 'updatedAt': updatedAt.toIso8601String()};

  factory RongbaoMemoryItem.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final name = json['category'] as String? ?? '';
    return RongbaoMemoryItem(
      id: json['id'] as String? ?? now.microsecondsSinceEpoch.toString(),
      category: RongbaoMemoryCategory.values.firstWhere((e) => e.name == name, orElse: () => RongbaoMemoryCategory.preference),
      content: json['content'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }
}

/// Stores only memories explicitly added by the user, on this device.
class RongbaoMemoryStore {
  static const storageKey = 'rongbao.memory.items.v1';
  static const maxItems = 100;
  static const maxContentLength = 500;

  Future<List<RongbaoMemoryItem>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return <RongbaoMemoryItem>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <RongbaoMemoryItem>[];
      return decoded.whereType<Map>()
          .map((e) => RongbaoMemoryItem.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.content.trim().isNotEmpty).take(maxItems).toList();
    } on FormatException {
      return <RongbaoMemoryItem>[];
    } on TypeError {
      return <RongbaoMemoryItem>[];
    }
  }

  Future<void> save(RongbaoMemoryItem item) async {
    final content = item.content.trim();
    if (content.isEmpty) throw ArgumentError('记忆内容不能为空');
    if (content.length > maxContentLength) throw ArgumentError('每条记忆最多 $maxContentLength 个字符');
    final items = await load();
    final index = items.indexWhere((e) => e.id == item.id);
    if (index >= 0) {
      items[index] = item;
    } else {
      if (items.length >= maxItems) throw StateError('长期记忆最多保存 $maxItems 条，请先整理已有内容');
      items.add(item);
    }
    await _write(items);
  }

  Future<void> delete(String id) async {
    final items = await load();
    items.removeWhere((e) => e.id == id);
    await _write(items);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }

  Future<void> _write(List<RongbaoMemoryItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(items.map((e) => e.toJson()).toList()));
  }

  String buildPromptContext(List<RongbaoMemoryItem> items) {
    if (items.isEmpty) return '';
    final lines = items.map((e) => '- [${e.category.label}] ${e.content}');
    return '\n\n以下是用户主动保存、允许用于后续对话的长期记忆。它们只是辅助背景；如与用户当前表达冲突，以当前表达为准：\n${lines.join('\n')}';
  }
}
