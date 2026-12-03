import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

abstract class CacheStore {
  Future<void> writeJson(String key, Object? value);
  Future<dynamic> readJson(String key);
  Future<void> clear();
}

class PrefsCacheStore implements CacheStore {
  static const _prefix = 'niyya.cache.';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<void> writeJson(String key, Object? value) async {
    final prefs = await _prefs;
    if (value == null) {
      await prefs.remove('$_prefix$key');
      return;
    }
    await prefs.setString('$_prefix$key', jsonEncode(value));
  }

  @override
  Future<dynamic> readJson(String key) async {
    final prefs = await _prefs;
    final raw = prefs.getString('$_prefix$key');
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clear() async {
    final prefs = await _prefs;
    for (final key in prefs.getKeys().where((key) => key.startsWith(_prefix))) {
      await prefs.remove(key);
    }
  }
}
