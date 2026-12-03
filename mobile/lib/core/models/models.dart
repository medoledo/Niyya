int asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

String asString(dynamic value) => value?.toString() ?? '';

DateTime? asDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

List<dynamic> asList(dynamic value) => value is List ? value : const [];

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

int _max(int a, int b) => a > b ? a : b;

class DashboardData {
  const DashboardData({
    required this.asOf,
    required this.financialDate,
    required this.currencyCode,
    required this.timezoneName,
    required this.month,
    required this.monthLabel,
    required this.daysLeft,
    required this.incomeReceivedMinor,
    required this.expectedIncomeMinor,
    required this.guaranteedIncomeMinor,
    required this.commitmentsDueMinor,
    required this.envelopePlanMinor,
    required this.spentMinor,
    required this.pendingTransactions,
    required this.recommendedSavingsMinor,
    required this.savingsAllocatedMinor,
    required this.minimumSavingsRate,
    required this.bufferTargetMinor,
    required this.liquidBalanceMinor,
    required this.protectedSavingsMinor,
    required this.spendableBalanceMinor,
    required this.goalsContributedThisMonthMinor,
    required this.planRemainingMinor,
    required this.safeToSpendMinor,
    required this.dailySafeToSpendMinor,
    required this.goals,
    required this.accounts,
    required this.envelopes,
    required this.upcomingCommitments,
    required this.warnings,
  });

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    return DashboardData(
      asOf: asString(json['as_of']),
      financialDate: asString(json['financial_date']),
      currencyCode: asString(json['currency_code']),
      timezoneName: asString(json['timezone_name']),
      month: asString(json['month']),
      monthLabel: asString(json['month_label']),
      daysLeft: asInt(json['days_left']),
      incomeReceivedMinor: asInt(json['income_received_minor']),
      expectedIncomeMinor: asInt(json['expected_income_minor']),
      guaranteedIncomeMinor: asInt(json['guaranteed_income_minor']),
      commitmentsDueMinor: asInt(json['commitments_due_minor']),
      envelopePlanMinor: asInt(json['envelope_plan_minor']),
      spentMinor: asInt(json['spent_minor']),
      pendingTransactions: asInt(json['pending_transactions']),
      recommendedSavingsMinor: asInt(json['recommended_savings_minor']),
      savingsAllocatedMinor: asInt(json['savings_allocated_minor']),
      minimumSavingsRate: asString(json['minimum_savings_rate']),
      bufferTargetMinor: asInt(json['buffer_target_minor']),
      liquidBalanceMinor: asInt(json['liquid_balance_minor']),
      protectedSavingsMinor: asInt(json['protected_savings_minor']),
      spendableBalanceMinor: asInt(json['spendable_balance_minor']),
      goalsContributedThisMonthMinor:
          asInt(json['goals_contributed_this_month_minor']),
      planRemainingMinor: asInt(json['plan_remaining_minor']),
      safeToSpendMinor: asInt(json['safe_to_spend_minor']),
      dailySafeToSpendMinor: asInt(json['daily_safe_to_spend_minor']),
      goals: asList(json['goals'])
          .map((item) => GoalSummary.fromJson(asMap(item)))
          .toList(),
      accounts: asList(json['accounts'])
          .map((item) => AccountSummary.fromJson(asMap(item)))
          .toList(),
      envelopes: asList(json['envelopes'])
          .map((item) => EnvelopeSummary.fromJson(asMap(item)))
          .toList(),
      upcomingCommitments: asList(json['upcoming_commitments'])
          .map((item) => UpcomingCommitment.fromJson(asMap(item)))
          .toList(),
      warnings: asList(json['warnings']).map(asString).toList(),
    );
  }

  final String asOf;
  final String financialDate;
  final String currencyCode;
  final String timezoneName;
  final String month;
  final String monthLabel;
  final int daysLeft;
  final int incomeReceivedMinor;
  final int expectedIncomeMinor;
  final int guaranteedIncomeMinor;
  final int commitmentsDueMinor;
  final int envelopePlanMinor;
  final int spentMinor;
  final int pendingTransactions;
  final int recommendedSavingsMinor;
  final int savingsAllocatedMinor;
  final String minimumSavingsRate;
  final int bufferTargetMinor;
  final int liquidBalanceMinor;
  final int protectedSavingsMinor;
  final int spendableBalanceMinor;
  final int goalsContributedThisMonthMinor;
  final int planRemainingMinor;
  final int safeToSpendMinor;
  final int dailySafeToSpendMinor;
  final List<GoalSummary> goals;
  final List<AccountSummary> accounts;
  final List<EnvelopeSummary> envelopes;
  final List<UpcomingCommitment> upcomingCommitments;
  final List<String> warnings;

  int get funRemainingMinor => envelopes
      .where((envelope) => envelope.kind == 'fun')
      .fold(0, (total, envelope) => total + _max(envelope.remainingMinor, 0));

  int get goalsTargetMinor =>
      goals.fold(0, (total, goal) => total + goal.targetMinor);

  double get goalsProgress {
    final targets = goalsTargetMinor;
    if (targets <= 0) return 0;
    final saved = goals.fold(0, (total, goal) => total + goal.savedMinor);
    return (saved / targets).clamp(0.0, 1.0);
  }
}

class GoalSummary {
  const GoalSummary({
    required this.id,
    required this.name,
    required this.goalType,
    required this.targetMinor,
    required this.savedMinor,
    required this.remainingMinor,
    required this.progress,
    required this.targetDate,
    required this.priority,
    required this.status,
  });

  factory GoalSummary.fromJson(Map<String, dynamic> json) {
    return GoalSummary(
      id: asString(json['id']),
      name: asString(json['name']),
      goalType: asString(json['goal_type']),
      targetMinor: asInt(json['target_minor']),
      savedMinor: asInt(json['saved_minor']),
      remainingMinor: asInt(json['remaining_minor']),
      progress: asDouble(json['progress']),
      targetDate: asDate(json['target_date']),
      priority: asInt(json['priority']),
      status: asString(json['status']),
    );
  }

  final String id;
  final String name;
  final String goalType;
  final int targetMinor;
  final int savedMinor;
  final int remainingMinor;
  final double progress;
  final DateTime? targetDate;
  final int priority;
  final String status;
}

class EnvelopeSummary {
  const EnvelopeSummary({
    required this.id,
    required this.name,
    required this.kind,
    required this.period,
    required this.plannedMinor,
    required this.spentMinor,
    required this.remainingMinor,
    required this.daysLeft,
    required this.dailyRemainingMinor,
    required this.periodStart,
    required this.periodEnd,
  });

  factory EnvelopeSummary.fromJson(Map<String, dynamic> json) {
    return EnvelopeSummary(
      id: asString(json['id']),
      name: asString(json['name']),
      kind: asString(json['kind']),
      period: asString(json['period']),
      plannedMinor: asInt(json['planned_minor']),
      spentMinor: asInt(json['spent_minor']),
      remainingMinor: asInt(json['remaining_minor']),
      daysLeft: asInt(json['days_left']),
      dailyRemainingMinor: asInt(json['daily_remaining_minor']),
      periodStart: asString(json['period_start']),
      periodEnd: asString(json['period_end']),
    );
  }

  final String id;
  final String name;
  final String kind;
  final String period;
  final int plannedMinor;
  final int spentMinor;
  final int remainingMinor;
  final int daysLeft;
  final int dailyRemainingMinor;
  final String periodStart;
  final String periodEnd;
}

class AccountSummary {
  const AccountSummary({
    required this.id,
    required this.name,
    required this.kind,
    required this.isArchived,
    required this.balanceMinor,
  });

  factory AccountSummary.fromJson(Map<String, dynamic> json) {
    return AccountSummary(
      id: asString(json['id']),
      name: asString(json['name']),
      kind: asString(json['kind']),
      isArchived: json['is_archived'] == true,
      balanceMinor: asInt(json['balance_minor']),
    );
  }

  final String id;
  final String name;
  final String kind;
  final bool isArchived;
  final int balanceMinor;
}

class UpcomingCommitment {
  const UpcomingCommitment({
    required this.id,
    required this.name,
    required this.amountMinor,
    required this.dueDate,
    required this.cadence,
  });

  factory UpcomingCommitment.fromJson(Map<String, dynamic> json) {
    return UpcomingCommitment(
      id: asString(json['id']),
      name: asString(json['name']),
      amountMinor: asInt(json['amount_minor']),
      dueDate: asString(json['due_date']),
      cadence: asString(json['cadence']),
    );
  }

  final String id;
  final String name;
  final int amountMinor;
  final String dueDate;
  final String cadence;
}

class AccountItem {
  const AccountItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.openingBalanceMinor,
    required this.balanceMinor,
    required this.isArchived,
  });

  factory AccountItem.fromJson(Map<String, dynamic> json) {
    return AccountItem(
      id: asString(json['id']),
      name: asString(json['name']),
      kind: asString(json['kind']),
      openingBalanceMinor: asInt(json['opening_balance_minor']),
      balanceMinor: asInt(json['balance_minor']),
      isArchived: json['is_archived'] == true,
    );
  }

  final String id;
  final String name;
  final String kind;
  final int openingBalanceMinor;
  final int balanceMinor;
  final bool isArchived;
}

class CategoryItem {
  const CategoryItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.icon,
    required this.color,
  });

  factory CategoryItem.fromJson(Map<String, dynamic> json) {
    return CategoryItem(
      id: asString(json['id']),
      name: asString(json['name']),
      kind: asString(json['kind']),
      icon: asString(json['icon']),
      color: asString(json['color']),
    );
  }

  final String id;
  final String name;
  final String kind;
  final String icon;
  final String color;
}

class TransactionItem {
  const TransactionItem({
    required this.id,
    required this.account,
    required this.category,
    required this.envelope,
    required this.kind,
    required this.incomeType,
    required this.amountMinor,
    required this.occurredAt,
    required this.merchant,
    required this.note,
    required this.source,
    required this.status,
  });

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      id: asString(json['id']),
      account: asString(json['account']),
      category: asString(json['category']),
      envelope: asString(json['envelope']),
      kind: asString(json['kind']),
      incomeType: asString(json['income_type']),
      amountMinor: asInt(json['amount_minor']),
      occurredAt: asDate(json['occurred_at']) ?? DateTime.now(),
      merchant: asString(json['merchant']),
      note: asString(json['note']),
      source: asString(json['source']),
      status: asString(json['status']),
    );
  }

  final String id;
  final String account;
  final String? category;
  final String? envelope;
  final String kind;
  final String incomeType;
  final int amountMinor;
  final DateTime occurredAt;
  final String merchant;
  final String note;
  final String source;
  final String status;

  bool get isIncome => kind == 'income';
  bool get isPending => status == 'pending';
}

class Goal {
  const Goal({
    required this.id,
    required this.name,
    required this.goalType,
    required this.targetMinor,
    required this.targetDate,
    required this.priority,
    required this.status,
    required this.note,
    required this.savedMinor,
    required this.remainingMinor,
    required this.progress,
    required this.monthlyRequiredMinor,
    required this.deadlineStatus,
  });

  factory Goal.fromJson(Map<String, dynamic> json) {
    return Goal(
      id: asString(json['id']),
      name: asString(json['name']),
      goalType: asString(json['goal_type']),
      targetMinor: asInt(json['target_minor']),
      targetDate: asDate(json['target_date']),
      priority: asInt(json['priority']),
      status: asString(json['status']),
      note: asString(json['note']),
      savedMinor: asInt(json['saved_minor']),
      remainingMinor: asInt(json['remaining_minor']),
      progress: asDouble(json['progress']),
      monthlyRequiredMinor: asInt(json['monthly_required_minor']),
      deadlineStatus: asString(json['deadline_status']),
    );
  }

  final String id;
  final String name;
  final String goalType;
  final int targetMinor;
  final DateTime? targetDate;
  final int priority;
  final String status;
  final String note;
  final int savedMinor;
  final int remainingMinor;
  final double progress;
  final int monthlyRequiredMinor;
  final String deadlineStatus;
}

class SavingsOption {
  const SavingsOption({
    required this.name,
    required this.monthlySavingsMinor,
    required this.coversRequiredGoals,
    required this.shortfallMinor,
  });

  factory SavingsOption.fromJson(Map<String, dynamic> json) {
    return SavingsOption(
      name: asString(json['name']),
      monthlySavingsMinor: asInt(json['monthly_savings_minor']),
      coversRequiredGoals: json['covers_required_goals'] == true,
      shortfallMinor: asInt(json['shortfall_minor']),
    );
  }

  final String name;
  final int monthlySavingsMinor;
  final bool coversRequiredGoals;
  final int shortfallMinor;
}

class PlannedGoal {
  const PlannedGoal({
    required this.id,
    required this.name,
    required this.goalType,
    required this.targetMinor,
    required this.savedMinor,
    required this.remainingMinor,
    required this.progress,
    required this.targetDate,
    required this.priority,
    required this.status,
    required this.monthsLeft,
    required this.requiredMonthlyMinor,
    required this.deadlineStatus,
  });

  factory PlannedGoal.fromJson(Map<String, dynamic> json) {
    return PlannedGoal(
      id: asString(json['id']),
      name: asString(json['name']),
      goalType: asString(json['goal_type']),
      targetMinor: asInt(json['target_minor']),
      savedMinor: asInt(json['saved_minor']),
      remainingMinor: asInt(json['remaining_minor']),
      progress: asDouble(json['progress']),
      targetDate: asDate(json['target_date']),
      priority: asInt(json['priority']),
      status: asString(json['status']),
      monthsLeft: json['months_left'] == null ? null : asInt(json['months_left']),
      requiredMonthlyMinor: json['required_monthly_minor'] == null
          ? null
          : asInt(json['required_monthly_minor']),
      deadlineStatus: asString(json['deadline_status']),
    );
  }

  final String id;
  final String name;
  final String goalType;
  final int targetMinor;
  final int savedMinor;
  final int remainingMinor;
  final double progress;
  final DateTime? targetDate;
  final int priority;
  final String status;
  final int? monthsLeft;
  final int? requiredMonthlyMinor;
  final String deadlineStatus;
}

class Recommendation {
  const Recommendation({
    required this.month,
    required this.currencyCode,
    required this.guaranteedIncomeMinor,
    required this.commitmentsDueMinor,
    required this.envelopePlanMinor,
    required this.maxSustainableSavingsMinor,
    required this.recommendedSavingsMinor,
    required this.minimumSavingsRate,
    required this.totalRequiredMonthlyMinor,
    required this.goals,
    required this.options,
    required this.warnings,
  });

  factory Recommendation.fromJson(Map<String, dynamic> json) {
    return Recommendation(
      month: asString(json['month']),
      currencyCode: asString(json['currency_code']),
      guaranteedIncomeMinor: asInt(json['guaranteed_income_minor']),
      commitmentsDueMinor: asInt(json['commitments_due_minor']),
      envelopePlanMinor: asInt(json['envelope_plan_minor']),
      maxSustainableSavingsMinor: asInt(json['max_sustainable_savings_minor']),
      recommendedSavingsMinor: asInt(json['recommended_savings_minor']),
      minimumSavingsRate: asString(json['minimum_savings_rate']),
      totalRequiredMonthlyMinor: asInt(json['total_required_monthly_minor']),
      goals: asList(json['goals'])
          .map((item) => PlannedGoal.fromJson(asMap(item)))
          .toList(),
      options: asList(json['options'])
          .map((item) => SavingsOption.fromJson(asMap(item)))
          .toList(),
      warnings: asList(json['warnings']).map(asString).toList(),
    );
  }

  final String month;
  final String currencyCode;
  final int guaranteedIncomeMinor;
  final int commitmentsDueMinor;
  final int envelopePlanMinor;
  final int maxSustainableSavingsMinor;
  final int recommendedSavingsMinor;
  final String minimumSavingsRate;
  final int totalRequiredMonthlyMinor;
  final List<PlannedGoal> goals;
  final List<SavingsOption> options;
  final List<String> warnings;
}

class CoolingOff {
  const CoolingOff({
    required this.recommended,
    required this.hours,
    required this.until,
  });

  factory CoolingOff.fromJson(Map<String, dynamic> json) {
    return CoolingOff(
      recommended: json['recommended'] == true,
      hours: asInt(json['hours']),
      until: asDate(json['until']),
    );
  }

  final bool recommended;
  final int hours;
  final DateTime? until;
}

class AffordabilityAlternative {
  const AffordabilityAlternative({
    required this.maxAffordableTodayMinor,
    required this.savePerWeekMinor,
    required this.weeksToAfford,
  });

  factory AffordabilityAlternative.fromJson(Map<String, dynamic> json) {
    return AffordabilityAlternative(
      maxAffordableTodayMinor: asInt(json['max_affordable_today_minor']),
      savePerWeekMinor: asInt(json['save_per_week_minor']),
      weeksToAfford: asInt(json['weeks_to_afford']),
    );
  }

  final int maxAffordableTodayMinor;
  final int savePerWeekMinor;
  final int weeksToAfford;
}

class GoalImpact {
  const GoalImpact({
    required this.id,
    required this.name,
    required this.targetMinor,
    required this.savedMinor,
    required this.remainingMinor,
    required this.progress,
    required this.estimatedDelayDays,
  });

  factory GoalImpact.fromJson(Map<String, dynamic> json) {
    return GoalImpact(
      id: asString(json['id']),
      name: asString(json['name']),
      targetMinor: asInt(json['target_minor']),
      savedMinor: asInt(json['saved_minor']),
      remainingMinor: asInt(json['remaining_minor']),
      progress: asDouble(json['progress']),
      estimatedDelayDays: json['estimated_delay_days'] == null
          ? null
          : asInt(json['estimated_delay_days']),
    );
  }

  final String id;
  final String name;
  final int targetMinor;
  final int savedMinor;
  final int remainingMinor;
  final double progress;
  final int? estimatedDelayDays;
}

class AffordabilityResult {
  const AffordabilityResult({
    required this.amountMinor,
    required this.currencyCode,
    required this.verdict,
    required this.headline,
    required this.reasons,
    required this.funRemainingMinor,
    required this.safeToSpendBeforeMinor,
    required this.safeToSpendAfterMinor,
    required this.dailySafeBeforeMinor,
    required this.dailySafeAfterMinor,
    required this.bufferTargetMinor,
    required this.bufferAfterMinor,
    required this.protectedSavingsMinor,
    required this.goalImpacts,
    required this.coolingOff,
    required this.alternative,
  });

  factory AffordabilityResult.fromJson(Map<String, dynamic> json) {
    return AffordabilityResult(
      amountMinor: asInt(json['amount_minor']),
      currencyCode: asString(json['currency_code']),
      verdict: asString(json['verdict']),
      headline: asString(json['headline']),
      reasons: asList(json['reasons']).map(asString).toList(),
      funRemainingMinor: asInt(json['fun_remaining_minor']),
      safeToSpendBeforeMinor: asInt(json['safe_to_spend_before_minor']),
      safeToSpendAfterMinor: asInt(json['safe_to_spend_after_minor']),
      dailySafeBeforeMinor: asInt(json['daily_safe_before_minor']),
      dailySafeAfterMinor: asInt(json['daily_safe_after_minor']),
      bufferTargetMinor: asInt(json['buffer_target_minor']),
      bufferAfterMinor: asInt(json['buffer_after_minor']),
      protectedSavingsMinor: asInt(json['protected_savings_minor']),
      goalImpacts: asList(json['goal_impacts'])
          .map((item) => GoalImpact.fromJson(asMap(item)))
          .toList(),
      coolingOff: CoolingOff.fromJson(asMap(json['cooling_off'])),
      alternative:
          AffordabilityAlternative.fromJson(asMap(json['alternative'])),
    );
  }

  final int amountMinor;
  final String currencyCode;
  final String verdict;
  final String headline;
  final List<String> reasons;
  final int funRemainingMinor;
  final int safeToSpendBeforeMinor;
  final int safeToSpendAfterMinor;
  final int dailySafeBeforeMinor;
  final int dailySafeAfterMinor;
  final int bufferTargetMinor;
  final int bufferAfterMinor;
  final int protectedSavingsMinor;
  final List<GoalImpact> goalImpacts;
  final CoolingOff coolingOff;
  final AffordabilityAlternative alternative;
}

class PolicyData {
  const PolicyData({
    required this.version,
    required this.minimumSavingsRate,
    required this.bufferTargetMinor,
    required this.windfallSavingsPct,
    required this.windfallWishlistPct,
    required this.windfallFunPct,
    required this.defaultEnvelopePeriod,
    required this.includeExpectedIncome,
    required this.coolingOffThresholdMinor,
    required this.coolingOffHours,
  });

  factory PolicyData.fromJson(Map<String, dynamic> json) {
    return PolicyData(
      version: asInt(json['version']),
      minimumSavingsRate: asString(json['minimum_savings_rate']),
      bufferTargetMinor: asInt(json['buffer_target_minor']),
      windfallSavingsPct: asInt(json['windfall_savings_pct']),
      windfallWishlistPct: asInt(json['windfall_wishlist_pct']),
      windfallFunPct: asInt(json['windfall_fun_pct']),
      defaultEnvelopePeriod: asString(json['default_envelope_period']),
      includeExpectedIncome: json['include_expected_income'] == true,
      coolingOffThresholdMinor: asInt(json['cooling_off_threshold_minor']),
      coolingOffHours: asInt(json['cooling_off_hours']),
    );
  }

  final int version;
  final String minimumSavingsRate;
  final int bufferTargetMinor;
  final int windfallSavingsPct;
  final int windfallWishlistPct;
  final int windfallFunPct;
  final String defaultEnvelopePeriod;
  final bool includeExpectedIncome;
  final int coolingOffThresholdMinor;
  final int coolingOffHours;
}

class SettingsData {
  const SettingsData({
    required this.currencyCode,
    required this.timezoneName,
    required this.locale,
    required this.weekStartsOn,
    required this.dayCutoffHour,
    required this.dailyReportTime,
    required this.adviceTone,
    required this.aiEnabled,
    required this.aiAllowReceiptImages,
    required this.aiAllowSmsText,
    required this.onboardingCompleted,
  });

  factory SettingsData.fromJson(Map<String, dynamic> json) {
    return SettingsData(
      currencyCode: asString(json['currency_code']),
      timezoneName: asString(json['timezone_name']),
      locale: asString(json['locale']),
      weekStartsOn: asInt(json['week_starts_on']),
      dayCutoffHour: asInt(json['day_cutoff_hour']),
      dailyReportTime: asString(json['daily_report_time']),
      adviceTone: asString(json['advice_tone']),
      aiEnabled: json['ai_enabled'] == true,
      aiAllowReceiptImages: json['ai_allow_receipt_images'] == true,
      aiAllowSmsText: json['ai_allow_sms_text'] == true,
      onboardingCompleted: json['onboarding_completed'] == true,
    );
  }

  final String currencyCode;
  final String timezoneName;
  final String locale;
  final int weekStartsOn;
  final int dayCutoffHour;
  final String dailyReportTime;
  final String adviceTone;
  final bool aiEnabled;
  final bool aiAllowReceiptImages;
  final bool aiAllowSmsText;
  final bool onboardingCompleted;
}

class ReportItem {
  const ReportItem({
    required this.id,
    required this.kind,
    required this.periodDate,
    required this.title,
    required this.narrative,
    required this.facts,
    required this.model,
    required this.status,
    required this.pushedAt,
    required this.createdAt,
  });

  factory ReportItem.fromJson(Map<String, dynamic> json) {
    return ReportItem(
      id: asString(json['id']),
      kind: asString(json['kind']),
      periodDate: asString(json['period_date']),
      title: asString(json['title']),
      narrative: asString(json['narrative']),
      facts: asMap(json['facts']),
      model: asString(json['model']),
      status: asString(json['status']),
      pushedAt: asDate(json['pushed_at']),
      createdAt: asDate(json['created_at']) ?? DateTime.now(),
    );
  }

  final String id;
  final String kind;
  final String periodDate;
  final String title;
  final String narrative;
  final Map<String, dynamic> facts;
  final String model;
  final String status;
  final DateTime? pushedAt;
  final DateTime createdAt;

  bool get isDaily => kind == 'daily';
  bool get wasPushed => pushedAt != null;
}
