import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../storage/cache_store.dart';
import '../storage/outbox_store.dart';
import '../storage/session_store.dart';

enum AppStatus { restoring, unauthenticated, authenticated }

class TransactionSaveResult {
  const TransactionSaveResult({this.queued = false, this.error});

  final bool queued;
  final String? error;

  bool get isSuccess => error == null || queued;
}

class AppController extends ChangeNotifier {
  AppController({
    SessionStore? sessionStore,
    CacheStore? cacheStore,
    OutboxStore? outboxStore,
  })  : _sessionStore = sessionStore ?? SecureSessionStore(),
        _cacheStore = cacheStore ?? PrefsCacheStore(),
        _outboxStore = outboxStore ?? PrefsOutboxStore() {
    _api = ApiClient(sessionStore: _sessionStore);
  }

  final SessionStore _sessionStore;
  final CacheStore _cacheStore;
  final OutboxStore _outboxStore;
  late final ApiClient _api;
  final _uuid = const Uuid();

  AppStatus status = AppStatus.restoring;
  String baseUrl = ApiClient.defaultBaseUrl;
  String? authError;
  String? dataError;
  bool authBusy = false;
  bool refreshing = false;
  bool offline = false;
  bool setupSkipped = false;
  int outboxCount = 0;
  DateTime? lastSyncedAt;

  DashboardData? dashboard;
  List<TransactionItem> transactions = [];
  List<Goal> goals = [];
  Recommendation? recommendation;
  List<AccountItem> accounts = [];
  List<CategoryItem> categories = [];
  PolicyData? policy;
  SettingsData? settings;
  List<ReportItem> reports = [];

  Future<String?> Function()? pushTokenProvider;
  bool _deviceRegistered = false;

  String get currencyCode =>
      dashboard?.currencyCode ?? settings?.currencyCode ?? 'EGP';

  bool get hasData => dashboard != null;

  bool get needsSetup =>
      status == AppStatus.authenticated &&
      dashboard != null &&
      accounts.isEmpty &&
      (dashboard?.guaranteedIncomeMinor ?? 0) == 0 &&
      !setupSkipped;

  int get funRemainingMinor => dashboard?.funRemainingMinor ?? 0;

  String? get insight {
    if (reports.isNotEmpty && reports.first.narrative.isNotEmpty) {
      return reports.first.narrative;
    }
    final warnings = [
      ...?dashboard?.warnings,
      ...?recommendation?.warnings,
    ];
    if (warnings.isNotEmpty) return warnings.first;
    if (goals.isNotEmpty) {
      final goal = goals.first;
      final percent = (goal.progress * 100).round();
      return '${goal.name} is $percent% funded. Keep the pace and it stays on track.';
    }
    if (dashboard != null) {
      return 'You are inside your plan. Add a goal to give the surplus a direction.';
    }
    return null;
  }

  Future<void> restore() async {
    try {
      final session = await _api.restoreSession();
      outboxCount = await _outboxStore.count();
      if (session == null) {
        status = AppStatus.unauthenticated;
        notifyListeners();
        return;
      }
      baseUrl = session.baseUrl;
      status = AppStatus.authenticated;
      refreshing = true;
      notifyListeners();
      await refreshAll();
    } catch (_) {
      status = AppStatus.unauthenticated;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    authBusy = true;
    authError = null;
    notifyListeners();
    try {
      await _api.login(
        baseUrl: serverUrl,
        username: username.trim(),
        password: password,
      );
      baseUrl = _api.baseUrl;
      setupSkipped = false;
      status = AppStatus.authenticated;
      await refreshAll();
      return true;
    } on ApiException catch (error) {
      authError = error.message;
      status = AppStatus.unauthenticated;
      return false;
    } catch (_) {
      authError = 'Sign in failed. Check the server and try again.';
      status = AppStatus.unauthenticated;
      return false;
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _api.logout();
    await _cacheStore.clear();
    await _outboxStore.write([]);
    outboxCount = 0;
    status = AppStatus.unauthenticated;
    authError = null;
    dataError = null;
    offline = false;
    setupSkipped = false;
    dashboard = null;
    transactions = [];
    goals = [];
    recommendation = null;
    accounts = [];
    categories = [];
    policy = null;
    settings = null;
    reports = [];
    _deviceRegistered = false;
    lastSyncedAt = null;
    notifyListeners();
  }

  void skipSetup() {
    setupSkipped = true;
    notifyListeners();
  }

  void clearAuthError() {
    if (authError == null) return;
    authError = null;
    notifyListeners();
  }

  Future<void> refreshAll({bool showSpinner = true}) async {
    if (status != AppStatus.authenticated) return;
    if (showSpinner) {
      refreshing = true;
      dataError = null;
      notifyListeners();
    }

    try {
      await _syncOutbox();
      final results = await Future.wait([
        _api.getDashboard(),
        _api.getTransactions(),
        _api.getGoals(),
        _api.getRecommendation(),
        _api.getAccounts(),
        _api.getCategories(),
        _api.getPolicy(),
        _api.getSettings(),
        _api.getReports(),
      ]);
      final dashboardRaw = results[0];
      final transactionsRaw = results[1];
      final goalsRaw = results[2];
      final recommendationRaw = results[3];
      final accountsRaw = results[4];
      final categoriesRaw = results[5];
      final policyRaw = results[6];
      final settingsRaw = results[7];
      final reportsRaw = results[8];

      final transactionList = _resultsList(transactionsRaw);
      final goalList = _resultsList(goalsRaw);
      final accountList = _resultsList(accountsRaw);
      final categoryList = _resultsList(categoriesRaw);
      final reportList = _resultsList(reportsRaw);

      await _cacheStore.writeJson('dashboard', dashboardRaw);
      await _cacheStore.writeJson('transactions', transactionList);
      await _cacheStore.writeJson('goals', goalList);
      await _cacheStore.writeJson('recommendation', recommendationRaw);
      await _cacheStore.writeJson('accounts', accountList);
      await _cacheStore.writeJson('categories', categoryList);
      await _cacheStore.writeJson('policy', policyRaw);
      await _cacheStore.writeJson('settings', settingsRaw);
      await _cacheStore.writeJson('reports', reportList);
      await _cacheStore.writeJson(
        'synced_at',
        DateTime.now().toIso8601String(),
      );

      _applyData(
        dashboardRaw: dashboardRaw,
        transactionList: transactionList,
        goalList: goalList,
        recommendationRaw: recommendationRaw,
        accountList: accountList,
        categoryList: categoryList,
        policyRaw: policyRaw,
        settingsRaw: settingsRaw,
        reportList: reportList,
      );
      offline = false;
      dataError = null;
      lastSyncedAt = DateTime.now();
      outboxCount = await _outboxStore.count();
      status = AppStatus.authenticated;
      await _registerPushToken();
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      await _loadCachedData();
      offline = error.isNetwork;
      dataError = error.message;
    } catch (_) {
      await _loadCachedData();
      dataError = 'Could not refresh your plan. Try again.';
    } finally {
      refreshing = false;
      notifyListeners();
    }
  }

  Future<TransactionSaveResult> addTransaction(
    Map<String, dynamic> payload,
  ) async {
    final data = Map<String, dynamic>.from(payload);
    data['id'] = data['id'] ?? _uuid.v4();
    data['occurred_at'] =
        data['occurred_at'] ?? DateTime.now().toUtc().toIso8601String();

    if (offline) {
      await _outboxStore.add(data);
      outboxCount = await _outboxStore.count();
      notifyListeners();
      return const TransactionSaveResult(
        queued: true,
        error: 'Saved offline; it will sync when the server is back.',
      );
    }

    try {
      await _api.createTransaction(data);
      await refreshAll(showSpinner: false);
      return const TransactionSaveResult();
    } on ApiException catch (error) {
      if (error.isNetwork) {
        await _outboxStore.add(data);
        outboxCount = await _outboxStore.count();
        offline = true;
        notifyListeners();
        return TransactionSaveResult(queued: true, error: error.message);
      }
      return TransactionSaveResult(error: error.message);
    }
  }

  Future<void> registerPushToken(String token) async {
    if (status != AppStatus.authenticated || token.trim().isEmpty) return;
    try {
      await _api.registerDevice(token.trim());
      _deviceRegistered = true;
    } on ApiException {
      // Push registration must never block the money flow.
    }
  }

  Future<void> _registerPushToken() async {
    if (_deviceRegistered || pushTokenProvider == null) return;
    try {
      final token = await pushTokenProvider!();
      if (token != null && token.isNotEmpty) {
        await _api.registerDevice(token);
        _deviceRegistered = true;
      }
    } on ApiException {
      // Retry on the next refresh.
    } catch (_) {
      // Firebase may not be ready yet; retry later.
    }
  }

  Future<String?> generateReport({String kind = 'daily'}) async {
    try {
      await _api.generateReport(kind: kind);
      await refreshAll(showSpinner: false);
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  Future<String?> createGoal({
    required String name,
    required int targetMinor,
    String goalType = 'general',
    DateTime? targetDate,
  }) async {
    try {
      await _api.createGoal({
        'name': name.trim(),
        'goal_type': goalType,
        'target_minor': targetMinor,
        if (targetDate != null)
          'target_date': _dateOnly(targetDate),
        'priority': 2,
      });
      await refreshAll(showSpinner: false);
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  Future<String?> contributeToGoal(
    String goalId, {
    required int amountMinor,
    String kind = 'deposit',
  }) async {
    try {
      await _api.contributeGoal(goalId, {
        'amount_minor': amountMinor,
        'kind': kind,
        'source': 'manual',
      });
      await refreshAll(showSpinner: false);
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  Future<AffordabilityResult> checkAffordability(
    int amountMinor, {
    String? goalId,
  }) async {
    final raw = await _api.checkAffordability({
      'amount_minor': amountMinor,
      'goal_id': ?goalId,
    });
    return AffordabilityResult.fromJson(raw);
  }

  Future<String?> createStarterPlan({
    required String accountName,
    required int openingBalanceMinor,
    required String incomeName,
    required int incomeAmountMinor,
    required int funEnvelopeMinor,
    required int goalTargetMinor,
    required double savingsRate,
  }) async {
    try {
      var accountList = accounts;
      if (accountList.isEmpty) {
        await _api.createAccount({
          'name': accountName.trim().isEmpty ? 'Cash' : accountName.trim(),
          'kind': 'cash',
          'opening_balance_minor': openingBalanceMinor,
        });
        final accountsRaw = await _api.getAccounts();
        accountList = _resultsList(accountsRaw)
            .map((item) => AccountItem.fromJson(asMap(item)))
            .toList();
      }
      if (accountList.isEmpty) {
        return 'Create a cash account before starting the plan.';
      }
      final accountId = accountList.first.id;

      if (categories.isEmpty) {
        for (final entry in const [
          ('Food', 'expense'),
          ('Transport', 'expense'),
          ('Fun', 'expense'),
          ('Bills', 'expense'),
          ('Allowance', 'income'),
          ('Gifts', 'income'),
        ]) {
          await _tryCreateCategory(entry.$1, entry.$2);
        }
      }

      if (incomeAmountMinor > 0) {
        await _api.createIncomeSource({
          'name': incomeName.trim().isEmpty ? 'Allowance' : incomeName.trim(),
          'kind': 'allowance',
          'amount_minor': incomeAmountMinor,
          'cadence': 'monthly',
          'next_date': _dateOnly(DateTime.now()),
          'certainty': 'guaranteed',
          'account': accountId,
        });
      }

      if (funEnvelopeMinor > 0) {
        final categoriesRaw = await _api.getCategories();
        final currentCategories = _resultsList(categoriesRaw)
            .map((item) => CategoryItem.fromJson(asMap(item)))
            .toList();
        CategoryItem? funCategory;
        for (final category in currentCategories) {
          if (category.name == 'Fun') {
            funCategory = category;
            break;
          }
        }
        await _api.createEnvelope({
          'name': 'Fun',
          'kind': 'fun',
          'amount_minor': funEnvelopeMinor,
          'period': 'weekly',
          if (funCategory != null) 'category': funCategory.id,
          'sort_order': 1,
        });
      }

      if (goalTargetMinor > 0) {
        await _api.createGoal({
          'name': 'Emergency buffer',
          'goal_type': 'emergency',
          'target_minor': goalTargetMinor,
          'target_date': _dateOnly(DateTime.now().add(const Duration(days: 90))),
          'priority': 1,
        });
      }

      if (savingsRate > 0) {
        await _api.patchPolicy({
          'minimum_savings_rate': savingsRate.toStringAsFixed(2),
        });
      }

      setupSkipped = false;
      await refreshAll(showSpinner: false);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not finish setup. Try again.';
    }
  }

  String categoryName(String? id) {
    if (id == null) return '';
    for (final category in categories) {
      if (category.id == id) return category.name;
    }
    return '';
  }

  String accountName(String? id) {
    if (id == null) return '';
    for (final account in accounts) {
      if (account.id == id) return account.name;
    }
    return '';
  }

  TransactionItem? transactionById(String? id) {
    if (id == null) return null;
    for (final item in transactions) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<void> _syncOutbox() async {
    final items = await _outboxStore.read();
    if (items.isEmpty) {
      outboxCount = 0;
      return;
    }
    for (final item in List<Map<String, dynamic>>.from(items)) {
      try {
        await _api.createTransaction(item);
        await _outboxStore.remove(asString(item['id']));
      } on ApiException catch (error) {
        if (error.statusCode == 401) rethrow;
        if (error.isNetwork) break;
        // Invalid or duplicate offline entries should not block the queue forever.
        await _outboxStore.remove(asString(item['id']));
      }
    }
    outboxCount = await _outboxStore.count();
  }

  Future<void> _loadCachedData() async {
    final dashboardRaw = await _cacheStore.readJson('dashboard');
    if (dashboardRaw is! Map) return;
    final transactionList = await _cacheStore.readJson('transactions');
    final goalList = await _cacheStore.readJson('goals');
    final recommendationRaw = await _cacheStore.readJson('recommendation');
    final accountList = await _cacheStore.readJson('accounts');
    final categoryList = await _cacheStore.readJson('categories');
    final policyRaw = await _cacheStore.readJson('policy');
    final settingsRaw = await _cacheStore.readJson('settings');
    final reportsRaw = await _cacheStore.readJson('reports');
    final syncedAtRaw = await _cacheStore.readJson('synced_at');

    _applyData(
      dashboardRaw: asMap(dashboardRaw),
      transactionList: transactionList is List ? transactionList : [],
      goalList: goalList is List ? goalList : [],
      recommendationRaw: asMap(recommendationRaw),
      accountList: accountList is List ? accountList : [],
      categoryList: categoryList is List ? categoryList : [],
      policyRaw: asMap(policyRaw),
      settingsRaw: asMap(settingsRaw),
      reportList: reportsRaw is List ? reportsRaw : [],
    );
    if (syncedAtRaw is String) {
      lastSyncedAt = DateTime.tryParse(syncedAtRaw);
    }
    offline = true;
  }

  void _applyData({
    required Map<String, dynamic> dashboardRaw,
    required List<dynamic> transactionList,
    required List<dynamic> goalList,
    required Map<String, dynamic> recommendationRaw,
    required List<dynamic> accountList,
    required List<dynamic> categoryList,
    required Map<String, dynamic> policyRaw,
    required Map<String, dynamic> settingsRaw,
    required List<dynamic> reportList,
  }) {
    dashboard = DashboardData.fromJson(dashboardRaw);
    transactions = transactionList
        .map((item) => TransactionItem.fromJson(asMap(item)))
        .toList();
    goals = goalList.map((item) => Goal.fromJson(asMap(item))).toList();
    recommendation = Recommendation.fromJson(recommendationRaw);
    accounts = accountList
        .map((item) => AccountItem.fromJson(asMap(item)))
        .toList();
    categories = categoryList
        .map((item) => CategoryItem.fromJson(asMap(item)))
        .toList();
    policy = PolicyData.fromJson(policyRaw);
    settings = SettingsData.fromJson(settingsRaw);
    reports = reportList
        .map((item) => ReportItem.fromJson(asMap(item)))
        .toList();
  }

  Future<void> _handleUnauthorized() async {
    await _api.logout();
    status = AppStatus.unauthenticated;
    dashboard = null;
    transactions = [];
    goals = [];
    recommendation = null;
    accounts = [];
    categories = [];
    policy = null;
    settings = null;
    reports = [];
    _deviceRegistered = false;
    dataError = null;
    offline = false;
    lastSyncedAt = null;
  }

  Future<void> _tryCreateCategory(String name, String kind) async {
    try {
      await _api.createCategory({'name': name, 'kind': kind});
    } on ApiException catch (error) {
      if (error.statusCode != 400) rethrow;
    }
  }

  List<dynamic> _resultsList(Map<String, dynamic> raw) {
    final results = raw['results'];
    return results is List ? results : const [];
  }

  String _dateOnly(DateTime value) =>
      value.toIso8601String().substring(0, 10);
}
