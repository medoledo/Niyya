import 'package:material_ui/material_ui.dart';

import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _generating = false;

  Future<void> _generate(String kind) async {
    final controller = AppScope.read(context);
    setState(() => _generating = true);
    final messenger = ScaffoldMessenger.of(context);
    final error = await controller.generateReport(kind: kind);
    if (!mounted) return;
    setState(() => _generating = false);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error ?? '${kind == 'weekly' ? 'Weekly' : 'Daily'} report generated.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final reports = controller.reports;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: () => controller.refreshAll(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
          children: [
            Text(
              'Insights',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Your reports, grounded in your numbers.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _generating ? null : () => _generate('daily'),
                    icon: _generating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Daily report'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _generating ? null : () => _generate('weekly'),
                    icon: const Icon(Icons.calendar_view_week_rounded, size: 18),
                    label: const Text('Weekly'),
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
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.34),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, color: scheme.primary, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Reports use pre-calculated totals. Gemini only writes the narrative, so the numbers stay exact.',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            if (reports.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.auto_awesome_outlined,
                      size: 34,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No reports yet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'A daily report is scheduled for your chosen time. You can also generate one now.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: _generating ? null : () => _generate('daily'),
                      child: const Text('Generate now'),
                    ),
                  ],
                ),
              )
            else
              for (final report in reports) ...[
                _ReportCard(
                  report: report,
                  currency:
                      report.facts['currency']?.toString() ??
                      controller.currencyCode,
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.currency});

  final ReportItem report;
  final String currency;

  int _int(String key) {
    final value = report.facts[key];
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDaily = report.isDaily;
    final spentKey = isDaily ? 'spent_today_minor' : 'spent_week_minor';
    final incomeKey = isDaily ? 'income_today_minor' : 'income_week_minor';
    final topCategories = report.facts['top_categories'];
    final topCategory = topCategories is List && topCategories.isNotEmpty
        ? Map<String, dynamic>.from(topCategories.first as Map)
        : null;
    final isGemini = report.model != 'template' && report.model.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  isDaily ? 'DAILY' : 'WEEKLY',
                  style: TextStyle(
                    color: scheme.onPrimaryContainer,
                    fontSize: 9,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isGemini ? 'Gemini' : 'Template',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (report.wasPushed)
                Icon(
                  Icons.notifications_active_outlined,
                  size: 15,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            report.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            report.narrative,
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Metric(
                label: isDaily ? 'Spent today' : 'Spent this week',
                value: formatMoney(_int(spentKey), currency: currency),
              ),
              const SizedBox(width: 12),
              _Metric(
                label: 'Safe left',
                value: formatMoney(
                  _int('safe_to_spend_minor'),
                  currency: currency,
                ),
              ),
              const SizedBox(width: 12),
              _Metric(
                label: isDaily ? 'Income today' : 'Income this week',
                value: formatMoney(_int(incomeKey), currency: currency),
              ),
            ],
          ),
          if (topCategory != null) ...[
            const SizedBox(height: 10),
            Text(
              'Top category: ${topCategory['name']} · ${formatMoney(_intFrom(topCategory['amount_minor']), currency: currency)}',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 10.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  int _intFrom(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
