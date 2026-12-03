import 'package:material_ui/material_ui.dart';

import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/state/app_controller.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    this.onOpenActivity,
    this.onOpenGoals,
    this.onOpenReports,
    this.onOpenSettings,
  });

  final VoidCallback? onOpenActivity;
  final VoidCallback? onOpenGoals;
  final VoidCallback? onOpenReports;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final dashboard = controller.dashboard;
    if (dashboard == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final scheme = Theme.of(context).colorScheme;
    final goals = dashboard.goals.take(2).toList();
    final envelopes = dashboard.envelopes.take(3).toList();
    final recent = controller.transactions.take(3).toList();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: () => controller.refreshAll(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(monthLabel: dashboard.monthLabel),
              if (dashboard.warnings.isNotEmpty) ...[
                const SizedBox(height: 14),
                _WarningCard(message: dashboard.warnings.first),
              ],
              const SizedBox(height: 22),
              _SafeToSpendCard(dashboard: dashboard),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      icon: Icons.local_fire_department_rounded,
                      iconColor: AppColors.amber,
                      label: 'Fun left',
                      value: formatMoney(
                        dashboard.funRemainingMinor,
                        currency: dashboard.currencyCode,
                      ),
                      note: _funPeriod(dashboard),
                      progress: _funProgress(dashboard),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      icon: Icons.savings_outlined,
                      iconColor: AppColors.emerald,
                      label: 'Goals saved',
                      value: formatMoney(
                        dashboard.protectedSavingsMinor,
                        currency: dashboard.currencyCode,
                      ),
                      note: 'of ${formatMoney(dashboard.goalsTargetMinor, currency: dashboard.currencyCode)} targets',
                      progress: dashboard.goalsProgress,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              _SectionHeader(
                title: 'Your goals',
                action: 'See all',
                onTap: onOpenGoals ?? () {},
              ),
              const SizedBox(height: 12),
              if (goals.isEmpty)
                _EmptyCard(
                  icon: Icons.flag_outlined,
                  title: 'Give your savings a direction',
                  body: 'Create a goal and Niyya will protect the money you set aside.',
                  action: 'Open goals',
                  onTap: onOpenGoals ?? () {},
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var index = 0; index < goals.length; index++) ...[
                      if (index > 0) const SizedBox(width: 12),
                      Expanded(
                        child: _GoalCard(
                          goal: goals[index],
                          color: _goalColor(index),
                          currency: dashboard.currencyCode,
                        ),
                      ),
                    ],
                  ],
                ),
              const SizedBox(height: 28),
              _SectionHeader(
                title: 'Envelopes',
                action: 'Plan',
                onTap: onOpenSettings ?? () {},
              ),
              const SizedBox(height: 12),
              if (envelopes.isEmpty)
                _EmptyCard(
                  icon: Icons.pie_chart_outline_rounded,
                  title: 'No envelopes yet',
                  body: 'A weekly fun budget keeps spontaneous spending from surprising you.',
                  action: 'Open settings',
                  onTap: onOpenSettings ?? () {},
                )
              else
                _SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      for (var index = 0; index < envelopes.length; index++) ...[
                        if (index > 0) const SizedBox(height: 18),
                        _EnvelopeRow(
                          envelope: envelopes[index],
                          color: envelopes[index].kind == 'fun'
                              ? AppColors.rose
                              : AppColors.sky,
                          currency: dashboard.currencyCode,
                        ),
                      ],
                    ],
                  ),
                ),
              if (dashboard.upcomingCommitments.isNotEmpty) ...[
                const SizedBox(height: 28),
                _SectionHeader(
                  title: 'Next bills',
                  action: '${dashboard.upcomingCommitments.length} upcoming',
                  onTap: onOpenSettings ?? () {},
                ),
                const SizedBox(height: 12),
                _SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var index = 0;
                          index < dashboard.upcomingCommitments.length &&
                              index < 3;
                          index++) ...[
                        if (index > 0)
                          Divider(height: 1, color: scheme.outlineVariant),
                        _CommitmentRow(
                          commitment: dashboard.upcomingCommitments[index],
                          currency: dashboard.currencyCode,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              _SectionHeader(
                title: 'Recent',
                action: 'View all',
                onTap: onOpenActivity ?? () {},
              ),
              const SizedBox(height: 12),
              _SurfaceCard(
                padding: EdgeInsets.zero,
                child: recent.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          'No transactions yet. Use the quick-add button.',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          for (var index = 0; index < recent.length; index++) ...[
                            if (index > 0)
                              Divider(height: 1, color: scheme.outlineVariant),
                            _TransactionRow(
                              transaction: recent[index],
                              controller: controller,
                            ),
                          ],
                        ],
                      ),
              ),
              const SizedBox(height: 18),
              if (controller.insight != null)
                _InsightCard(
                  message: controller.insight!,
                  onTap: onOpenReports,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _funPeriod(DashboardData dashboard) {
    final fun = dashboard.envelopes.where((item) => item.kind == 'fun');
    if (fun.isEmpty) return 'no fun envelope';
    return fun.first.period == 'weekly' ? 'this week' : 'this month';
  }

  double _funProgress(DashboardData dashboard) {
    final fun = dashboard.envelopes.where((item) => item.kind == 'fun');
    if (fun.isEmpty || fun.first.plannedMinor <= 0) return 0;
    return (fun.first.remainingMinor / fun.first.plannedMinor).clamp(0.0, 1.0);
  }

  Color _goalColor(int index) => index.isEven ? AppColors.sky : AppColors.rose;
}

class _Header extends StatelessWidget {
  const _Header({required this.monthLabel});

  final String monthLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greetingFor(DateTime.now()).toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Text(
                    'Niyya',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      monthLabel.split(' ').first,
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          onPressed: () {},
          icon: const Icon(Icons.notifications_none_rounded),
          style: IconButton.styleFrom(
            backgroundColor: scheme.surface,
            foregroundColor: scheme.onSurface,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.emerald, AppColors.mint],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Center(
            child: Text(
              'N',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SafeToSpendCard extends StatelessWidget {
  const _SafeToSpendCard({required this.dashboard});

  final DashboardData dashboard;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.emeraldDeep, AppColors.emerald, Color(0xFF14946A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -55,
              top: -70,
              child: _Glow(size: 190, opacity: 0.10),
            ),
            Positioned(
              right: 60,
              bottom: -70,
              child: _Glow(size: 130, opacity: 0.07),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.shield_moon_outlined,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'SAFE TO SPEND TODAY',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    formatMoney(
                      dashboard.dailySafeToSpendMinor,
                      currency: dashboard.currencyCode,
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.4,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'After commitments, savings and your buffer.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HeroPill(
                        icon: Icons.calendar_today_rounded,
                        text: '${dashboard.daysLeft} days left',
                      ),
                      _HeroPill(
                        icon: Icons.account_balance_wallet_outlined,
                        text:
                            '${formatMoney(dashboard.safeToSpendMinor, currency: dashboard.currencyCode, withCurrency: false)} this month',
                      ),
                      _HeroPill(
                        icon: Icons.lock_outline_rounded,
                        text:
                            '${formatMoney(dashboard.bufferTargetMinor, currency: dashboard.currencyCode, withCurrency: false)} buffer',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.86), size: 13),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, size: 17, color: AppColors.amber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 11.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.note,
    required this.progress,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String note;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: scheme.outlineVariant,
              valueColor: AlwaysStoppedAnimation(iconColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.color,
    required this.currency,
  });

  final GoalSummary goal;
  final Color color;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final eta = goal.targetDate == null
        ? 'No deadline'
        : 'By ${shortDate(goal.targetDate)}';
    return _SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  goal.goalType == 'emergency'
                      ? Icons.shield_outlined
                      : Icons.flag_outlined,
                  color: color,
                  size: 18,
                ),
              ),
              const Spacer(),
              Text(
                '${(goal.progress * 100).round()}%',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            goal.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            '${formatMoney(goal.savedMinor, currency: currency)} of ${formatMoney(goal.targetMinor, currency: currency)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: goal.progress.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: scheme.outlineVariant,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 9),
          Text(
            eta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _EnvelopeRow extends StatelessWidget {
  const _EnvelopeRow({
    required this.envelope,
    required this.color,
    required this.currency,
  });

  final EnvelopeSummary envelope;
  final Color color;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = envelope.plannedMinor <= 0
        ? 0.0
        : (envelope.remainingMinor / envelope.plannedMinor).clamp(0.0, 1.0);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            envelope.kind == 'fun'
                ? Icons.celebration_outlined
                : Icons.shopping_basket_outlined,
            color: color,
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    envelope.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    envelope.period,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 10.5,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${formatMoney(envelope.remainingMinor, currency: currency)} left',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: scheme.outlineVariant,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommitmentRow extends StatelessWidget {
  const _CommitmentRow({required this.commitment, required this.currency});

  final UpcomingCommitment commitment;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final due = DateTime.tryParse(commitment.dueDate);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.sky.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.event_available_outlined,
              color: AppColors.sky,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  commitment.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  due == null ? '' : 'Due ${monthDay(due)}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            formatMoney(commitment.amountMinor, currency: currency),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.transaction, required this.controller});

  final TransactionItem transaction;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final category = controller.categoryName(transaction.category);
    final account = controller.accountName(transaction.account);
    final title = transaction.merchant.isNotEmpty
        ? transaction.merchant
        : category.isNotEmpty
            ? category
            : transaction.isIncome
                ? 'Income'
                : 'Expense';
    final subtitle = [
      if (category.isNotEmpty) category,
      if (account.isNotEmpty) account,
      relativeDay(transaction.occurredAt),
    ].join(' · ');
    final positive = transaction.isIncome;
    final color = positive
        ? AppColors.emerald
        : transaction.isPending
            ? AppColors.amber
            : AppColors.rose;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              positive
                  ? Icons.south_west_rounded
                  : transaction.isPending
                      ? Icons.pending_actions_rounded
                      : Icons.north_east_rounded,
              color: color,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${positive ? '+' : '-'}${formatMoney(transaction.amountMinor, currency: controller.currencyCode)}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: positive ? AppColors.emerald : scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.message, this.onTap});

  final String message;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: scheme.primaryContainer.withValues(alpha: 0.46),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: scheme.primary.withValues(alpha: 0.12)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: scheme.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NIYYA INSIGHT',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 10,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      message,
                      style: const TextStyle(fontSize: 13, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.action,
    required this.onTap,
  });

  final String title;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const Spacer(),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.primary,
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: Text(action),
        ),
      ],
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: child,
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _SurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: onTap,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(action),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
