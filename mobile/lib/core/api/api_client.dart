import 'dart:async';

import 'package:dio/dio.dart';

import '../storage/session_store.dart';

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.isNetwork = false,
    this.fields = const {},
  });

  final String message;
  final int? statusCode;
  final bool isNetwork;
  final Map<String, dynamic> fields;

  @override
  String toString() => message;
}

class AuthTokens {
  const AuthTokens({required this.access, required this.refresh});

  final String access;
  final String refresh;
}

class ApiClient {
  ApiClient({required this.sessionStore}) {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
        headers: const {'Accept': 'application/json'},
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (_access != null && !options.path.contains('/auth/token')) {
            options.headers['Authorization'] = 'Bearer $_access';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final path = error.requestOptions.path;
          final canRefresh = error.response?.statusCode == 401 &&
              !path.contains('/auth/token') &&
              error.requestOptions.extra['niyya_retried'] != true &&
              _refresh != null;
          if (canRefresh) {
            final refreshed = await _refreshAccessToken();
            if (refreshed) {
              final options = error.requestOptions;
              options.extra['niyya_retried'] = true;
              options.headers['Authorization'] = 'Bearer $_access';
              try {
                final response = await _dio.fetch(options);
                return handler.resolve(response);
              } catch (_) {
                // fall through to the original error
              }
            } else {
              await sessionStore.clear();
              _access = null;
              _refresh = null;
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final SessionStore sessionStore;
  late final Dio _dio;

  String? _baseUrl;
  String? _access;
  String? _refresh;
  Future<bool>? _refreshFuture;

  String get baseUrl => _baseUrl ?? '';
  bool get hasSession => _access != null && _refresh != null;

  static const defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static String normalizeBaseUrl(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return '';
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (url.endsWith('/api/v1')) {
      url = url.substring(0, url.length - 7);
    }
    return url;
  }

  void _configure(String baseUrl) {
    _baseUrl = normalizeBaseUrl(baseUrl);
    _dio.options.baseUrl = _baseUrl!;
  }

  Future<StoredSession?> restoreSession() async {
    final session = await sessionStore.read();
    if (session == null) return null;
    _configure(session.baseUrl);
    _access = session.access;
    _refresh = session.refresh;
    return session;
  }

  Future<AuthTokens> login({
    required String baseUrl,
    required String username,
    required String password,
  }) async {
    _configure(baseUrl);
    _access = null;
    _refresh = null;
    final data = await _post(
      '/api/v1/auth/token/',
      {'username': username, 'password': password},
    );
    final access = data['access']?.toString();
    final refresh = data['refresh']?.toString();
    if (access == null || refresh == null) {
      throw const ApiException('The server did not return a session.');
    }
    _access = access;
    _refresh = refresh;
    await sessionStore.save(
      StoredSession(baseUrl: _baseUrl!, access: access, refresh: refresh),
    );
    return AuthTokens(access: access, refresh: refresh);
  }

  Future<void> logout() async {
    await sessionStore.clear();
    _access = null;
    _refresh = null;
  }

  Future<bool> _refreshAccessToken() {
    if (_refreshFuture != null) return _refreshFuture!;
    final future = _performRefresh();
    _refreshFuture = future;
    future.whenComplete(() => _refreshFuture = null);
    return future;
  }

  Future<bool> _performRefresh() async {
    if (_baseUrl == null || _refresh == null) return false;
    try {
      final dio = Dio(
        BaseOptions(
          baseUrl: _baseUrl!,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
          headers: const {'Accept': 'application/json'},
        ),
      );
      final response = await dio.post(
        '/api/v1/auth/token/refresh/',
        data: {'refresh': _refresh},
      );
      final data = response.data;
      if (data is! Map) return false;
      final access = data['access']?.toString();
      if (access == null) return false;
      final refresh = data['refresh']?.toString() ?? _refresh!;
      _access = access;
      _refresh = refresh;
      await sessionStore.save(
        StoredSession(baseUrl: _baseUrl!, access: access, refresh: refresh),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> getDashboard({String? month}) =>
      _get('/api/v1/dashboard/', query: month == null ? null : {'month': month});

  Future<Map<String, dynamic>> getTransactions() =>
      _get('/api/v1/transactions/');

  Future<Map<String, dynamic>> getGoals() => _get('/api/v1/goals/');

  Future<Map<String, dynamic>> getRecommendation() =>
      _get('/api/v1/plan/recommendation/');

  Future<Map<String, dynamic>> getAccounts() => _get('/api/v1/accounts/');

  Future<Map<String, dynamic>> getCategories() =>
      _get('/api/v1/categories/');

  Future<Map<String, dynamic>> getPolicy() => _get('/api/v1/policy/');

  Future<Map<String, dynamic>> getSettings() => _get('/api/v1/settings/');

  Future<Map<String, dynamic>> getReports() => _get('/api/v1/reports/');

  Future<Map<String, dynamic>> registerDevice(String token) =>
      _post('/api/v1/devices/', {'token': token, 'platform': 'android'});

  Future<Map<String, dynamic>> generateReport({String kind = 'daily'}) =>
      _post('/api/v1/reports/generate/', {'kind': kind});

  Future<Map<String, dynamic>> createTransaction(
    Map<String, dynamic> payload,
  ) =>
      _post('/api/v1/transactions/', payload);

  Future<Map<String, dynamic>> createGoal(Map<String, dynamic> payload) =>
      _post('/api/v1/goals/', payload);

  Future<Map<String, dynamic>> contributeGoal(
    String goalId,
    Map<String, dynamic> payload,
  ) =>
      _post('/api/v1/goals/$goalId/contribute/', payload);

  Future<Map<String, dynamic>> checkAffordability(
    Map<String, dynamic> payload,
  ) =>
      _post('/api/v1/affordability/check/', payload);

  Future<Map<String, dynamic>> createCategory(
    Map<String, dynamic> payload,
  ) =>
      _post('/api/v1/categories/', payload);

  Future<Map<String, dynamic>> createAccount(Map<String, dynamic> payload) =>
      _post('/api/v1/accounts/', payload);

  Future<Map<String, dynamic>> createIncomeSource(
    Map<String, dynamic> payload,
  ) =>
      _post('/api/v1/income-sources/', payload);

  Future<Map<String, dynamic>> createEnvelope(
    Map<String, dynamic> payload,
  ) =>
      _post('/api/v1/envelopes/', payload);

  Future<Map<String, dynamic>> patchPolicy(Map<String, dynamic> payload) =>
      _patch('/api/v1/policy/', payload);

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, dynamic>? query,
  }) {
    return _request(() => _dio.get(path, queryParameters: query));
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> payload,
  ) {
    return _request(() => _dio.post(path, data: payload));
  }

  Future<Map<String, dynamic>> _patch(
    String path,
    Map<String, dynamic> payload,
  ) {
    return _request(() => _dio.patch(path, data: payload));
  }

  Future<Map<String, dynamic>> _request(
    Future<Response<dynamic>> Function() call,
  ) async {
    try {
      final response = await call();
      final data = response.data;
      if (data is Map<String, dynamic>) return data;
      if (data is Map) return Map<String, dynamic>.from(data);
      if (data is List) return {'results': data};
      return {};
    } on DioException catch (error) {
      throw _toApiException(error);
    }
  }

  ApiException _toApiException(DioException error) {
    final response = error.response;
    final statusCode = response?.statusCode;
    final data = response?.data;

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.connectionError ||
        response == null) {
      return const ApiException(
        "Can't reach the server. Check the URL and your connection.",
        isNetwork: true,
      );
    }

    var message = 'Something went wrong. Try again.';
    var fields = <String, dynamic>{};
    if (data is Map) {
      fields = Map<String, dynamic>.from(data);
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) {
        message = detail;
      } else {
        for (final value in data.values) {
          if (value is String && value.isNotEmpty) {
            message = value;
            break;
          }
          if (value is List && value.isNotEmpty) {
            message = value.first.toString();
            break;
          }
        }
      }
    }
    if (statusCode == 401) {
      message = 'Your session expired. Sign in again.';
    }
    if (statusCode != null && statusCode >= 500) {
      message = 'The server had a problem. Try again in a moment.';
    }
    return ApiException(
      message,
      statusCode: statusCode,
      fields: fields,
    );
  }
}
