import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StoredSession {
  const StoredSession({
    required this.baseUrl,
    required this.access,
    required this.refresh,
  });

  final String baseUrl;
  final String access;
  final String refresh;
}

abstract class SessionStore {
  Future<StoredSession?> read();
  Future<void> save(StoredSession session);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _baseUrlKey = 'niyya.base_url';
  static const _accessKey = 'niyya.access';
  static const _refreshKey = 'niyya.refresh';

  @override
  Future<StoredSession?> read() async {
    final baseUrl = await _storage.read(key: _baseUrlKey);
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    if (baseUrl == null || access == null || refresh == null) {
      return null;
    }
    return StoredSession(baseUrl: baseUrl, access: access, refresh: refresh);
  }

  @override
  Future<void> save(StoredSession session) async {
    await _storage.write(key: _baseUrlKey, value: session.baseUrl);
    await _storage.write(key: _accessKey, value: session.access);
    await _storage.write(key: _refreshKey, value: session.refresh);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _baseUrlKey);
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}
