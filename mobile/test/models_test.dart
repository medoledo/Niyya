import 'package:flutter_test/flutter_test.dart';

import 'package:niyya/core/models/models.dart';

void main() {
  test('parses the dashboard contract', () {
    final dashboard = DashboardData.fromJson({
      'as_of': '2026-12-03T10:00:00Z',
      'financial_date': '2026-12-03',
      'currency_code': 'EGP',
      'timezone_name': 'Africa/Cairo',
      'month': '2026-12',
      'month_label': 'December 2026',
      'days_left': 29,
      'income_received_minor': 300000,
      'expected_income_minor': 0,
      'guaranteed_income_minor': 300000,
      'commitments_due_minor': 15000,
      'envelope_plan_minor': 227143,
      'spent_minor': 17000,
      'pending_transactions': 0,
      'recommended_savings_minor': 30000,
      'savings_allocated_minor': 30000,
      'minimum_savings_rate': '10.00',
      'buffer_target_minor': 150000,
      'liquid_balance_minor': 428000,
      'protected_savings_minor': 145000,
      'spendable_balance_minor': 283000,
      'goals_contributed_this_month_minor': 0,
      'plan_remaining_minor': 238000,
      'safe_to_spend_minor': 118000,
      'daily_safe_to_spend_minor': 3933,
      'goals': [
        {
          'id': 'goal-1',
          'name': 'Emergency buffer',
          'goal_type': 'emergency',
          'target_minor': 300000,
          'saved_minor': 100000,
          'remaining_minor': 200000,
          'progress': 0.3333,
          'target_date': '2027-03-02',
          'priority': 1,
          'status': 'active',
        },
      ],
      'accounts': [
        {
          'id': 'acc-1',
          'name': 'Cash',
          'kind': 'cash',
          'is_archived': false,
          'balance_minor': 428000,
        },
      ],
      'envelopes': [
        {
          'id': 'env-1',
          'name': 'Fun',
          'kind': 'fun',
          'period': 'weekly',
          'planned_minor': 40000,
          'spent_minor': 12000,
          'remaining_minor': 28000,
          'days_left': 2,
          'daily_remaining_minor': 14000,
          'period_start': '2026-11-28',
          'period_end': '2026-12-04',
        },
      ],
      'upcoming_commitments': [
        {
          'id': 'commit-1',
          'name': 'Phone bill',
          'amount_minor': 15000,
          'due_date': '2026-12-07',
          'cadence': 'monthly',
        },
      ],
      'warnings': <String>[],
    });

    expect(dashboard.safeToSpendMinor, 118000);
    expect(dashboard.funRemainingMinor, 28000);
    expect(dashboard.goals.single.progress, closeTo(0.3333, 0.0001));
    expect(dashboard.goalsTargetMinor, 300000);
    expect(dashboard.upcomingCommitments.single.name, 'Phone bill');
  });

  test('parses a paginated transaction list', () {
    final transaction = TransactionItem.fromJson({
      'id': 'tx-1',
      'account': 'acc-1',
      'category': 'cat-1',
      'envelope': null,
      'kind': 'expense',
      'income_type': '',
      'amount_minor': 12000,
      'occurred_at': '2026-12-03T10:00:00Z',
      'merchant': 'Coffee',
      'note': '',
      'source': 'manual',
      'status': 'confirmed',
    });

    expect(transaction.kind, 'expense');
    expect(transaction.isIncome, isFalse);
    expect(transaction.amountMinor, 12000);
    expect(transaction.merchant, 'Coffee');
  });
}
