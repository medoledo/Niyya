import 'package:flutter_test/flutter_test.dart';

import 'package:niyya/app.dart';
import 'package:niyya/core/state/app_controller.dart';
import 'package:niyya/core/storage/cache_store.dart';
import 'package:niyya/core/storage/outbox_store.dart';
import 'package:niyya/core/storage/session_store.dart';

void main() {
  testWidgets('unauthenticated users land on the sign-in screen', (
    tester,
  ) async {
    final controller = AppController(
      sessionStore: MemorySessionStore(),
      cacheStore: MemoryCacheStore(),
      outboxStore: MemoryOutboxStore(),
    );
    await controller.restore();

    await tester.pumpWidget(NiyyaApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Niyya'), findsOneWidget);
    expect(find.textContaining('demo / niyya-demo-123'), findsOneWidget);
  });
}

class MemorySessionStore implements SessionStore {
  StoredSession? _session;

  @override
  Future<void> clear() async => _session = null;

  @override
  Future<StoredSession?> read() async => _session;

  @override
  Future<void> save(StoredSession session) async => _session = session;
}

class MemoryCacheStore implements CacheStore {
  final Map<String, Object?> _values = {};

  @override
  Future<void> clear() async => _values.clear();

  @override
  Future<dynamic> readJson(String key) async => _values[key];

  @override
  Future<void> writeJson(String key, Object? value) async {
    _values[key] = value;
  }
}

class MemoryOutboxStore implements OutboxStore {
  List<Map<String, dynamic>> _items = [];

  @override
  Future<void> add(Map<String, dynamic> item) async => _items.add(item);

  @override
  Future<int> count() async => _items.length;

  @override
  Future<List<Map<String, dynamic>>> read() async =>
      List<Map<String, dynamic>>.from(_items);

  @override
  Future<void> remove(String id) async =>
      _items.removeWhere((item) => item['id'] == id);

  @override
  Future<void> write(List<Map<String, dynamic>> items) async =>
      _items = List<Map<String, dynamic>>.from(items);
}
