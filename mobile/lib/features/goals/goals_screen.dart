import 'package:material_ui/material_ui.dart';

import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';
import 'goal_sheets.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final goals = controller.goals;
    final recommendation = controller.recommendation;
    final saved = goals.fold<int>(0, (total, goal) => total + goal.savedMinor);
    final targets =
        goals.fold<int>(0, (total, goal) => total + goal.targetMinor);
    final progress = targets <= 0 ? 0.0 : (saved / targets).clamp(0.0, 1.0);
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: () => controller.refreshAll(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
          children: [
            Text('Goals', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              'Save with intention, not guilt.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF16342A), AppColors.emerald],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TOTAL SET ASIDE',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 10.5,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    formatMoney(saved, currency: controller.currencyCode),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Across ${goals.length} goal${goals.length == 1 ? '' : 's'} · protected from spending',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      valueColor: const AlwaysStoppedAnimation(AppColors.lime),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => showAffordabilitySheet(context),
                    icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                    label: const Text('Afford check'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showAddGoalSheet(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New goal'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      side: BorderSide(color: scheme.outline),
                    ),
                  ),
                ),
              ],
            ),
            if (recommendation != null) ...[
              const SizedBox(height: 20),
              _RecommendationCard(
                recommendation: recommendation,
                currency: controller.currencyCode,
              ),
            ],
            const SizedBox(height: 26),
            Row(
              children: [
                Text(
                  'Your goals',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                if (goals.isNotEmpty)
                  Text(
                    '${(progress * 100).round()}% of targets',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (goals.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.flag_outlined,
                      size: 32,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No goals yet',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Create one to tell Niyya what your savings are for.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => showAddGoalSheet(context),
                      child: const Text('Add your first goal'),
                    ),
                  ],
                ),
              )
            else
              for (final goal in goals) ...[
                _GoalTile(
                  goal: goal,
                  currency: controller.currencyCode,
                  color: _goalColor(goal.goalType),
                ),
                const SizedBox(height: 12),
              ],
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(Icons.bookmark_border_rounded, color: scheme.primary),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Wishlist and affordability snapshots are next in the UX queue.',
                      style: TextStyle(fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _goalColor(String type) => switch (type) {
        'emergency' => AppColors.sky,
        'purchase' => AppColors.rose,
        'event' => AppColors.amber,
        _ => AppColors.emerald,
      };
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.currency,
  });

  final Recommendation recommendation;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    SavingsOption? balanced;
    for (final option in recommendation.options) {
      if (option.name == 'balanced') {
        balanced = option;
        break;
      }
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_graph_rounded, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'SAVINGS ADVISOR',
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'A balanced pace is ${formatMoney(balanced?.monthlySavingsMinor ?? recommendation.recommendedSavingsMinor, currency: currency)}/month.',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Up to ${formatMoney(recommendation.maxSustainableSavingsMinor, currency: currency)} is sustainable after commitments and envelopes.',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
          if (recommendation.totalRequiredMonthlyMinor > 0) ...[
            const SizedBox(height: 10),
            Text(
              recommendation.totalRequiredMonthlyMinor >
                      recommendation.maxSustainableSavingsMinor
                  ? 'Your deadline goals ask for ${formatMoney(recommendation.totalRequiredMonthlyMinor, currency: currency)}/month. That is currently above the sustainable pace.'
                  : 'Your deadline goals need ${formatMoney(recommendation.totalRequiredMonthlyMinor, currency: currency)}/month and fit the current plan.',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GoalTile extends StatelessWidget {
  const _GoalTile({
    required this.goal,
    required this.currency,
    required this.color,
  });

  final Goal goal;
  final String currency;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final deadline = goal.targetDate == null
        ? 'No deadline'
        : 'Target ${shortDate(goal.targetDate)}';
    final required = goal.monthlyRequiredMinor > 0
        ? 'Needs ${formatMoney(goal.monthlyRequiredMinor, currency: currency)}/month'
        : 'No monthly requirement';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  goal.goalType == 'emergency'
                      ? Icons.shield_outlined
                      : Icons.flag_outlined,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatMoney(goal.savedMinor, currency: currency)} of ${formatMoney(goal.targetMinor, currency: currency)}',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${(goal.progress * 100).round()}%',
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: goal.progress.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: scheme.outlineVariant,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deadline,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      required,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => showContributeSheet(context, goal),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add money'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
