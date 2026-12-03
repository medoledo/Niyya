import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

abstract class OutboxStore {
  Future<List<Map<String, dynamic>>> read();
  Future<void> write(List<Map<String, dynamic>> items);
  Future<void> add(Map<String, dynamic> item);
  Future<void> remove(String id);
  Future<int> count();
}

class PrefsOutboxStore implements OutboxStore {
  static const _key = 'niyya.outbox';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<List<Map<String, dynamic>>> read() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> write(List<Map<String, dynamic>> items) async {
    final prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(items));
  }

  @override
  Future<void> add(Map<String, dynamic> item) async {
    final items = await read();
    items.add(item);
    await write(items);
  }

  @override
  Future<void> remove(String id) async {
    final items = await read();
    items.removeWhere((item) => item['id'] == id);
    await write(items);
  }

  @override
  Future<int> count() async => (await read()).length;
}
