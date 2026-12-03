import 'package:material_ui/material_ui.dart';

import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/state/app_controller.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int _filter = 0;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final dashboard = controller.dashboard;
    final scheme = Theme.of(context).colorScheme;
    final query = _search.text.trim().toLowerCase();

    final filtered = controller.transactions.where((transaction) {
      final matchesFilter = switch (_filter) {
        1 => !transaction.isIncome,
        2 => transaction.isIncome,
        3 => transaction.isPending,
        _ => true,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      final haystack = [
        transaction.merchant,
        transaction.note,
        controller.categoryName(transaction.category),
        controller.accountName(transaction.account),
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();

    final grouped = <String, List<TransactionItem>>{};
    for (final transaction in filtered) {
      grouped.putIfAbsent(relativeDay(transaction.occurredAt), () => []).add(
            transaction,
          );
    }

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: () => controller.refreshAll(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
          children: [
            Text('Activity', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              'Everything in one ledger.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search merchant or note',
                        hintStyle: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 14,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  if (_search.text.isNotEmpty)
                    IconButton(
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (index, label) in const [
                    (0, 'All'),
                    (1, 'Expenses'),
                    (2, 'Income'),
                    (3, 'Pending'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: _filter == index,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = index),
                        selectedColor: scheme.primaryContainer,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _filter == index
                              ? scheme.onPrimaryContainer
                              : scheme.onSurfaceVariant,
                        ),
                        side: BorderSide(color: scheme.outlineVariant),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _SummaryTile(
                    label: 'Spent this month',
                    value: formatMoney(
                      dashboard?.spentMinor ?? 0,
                      currency: controller.currencyCode,
                    ),
                    icon: Icons.south_west_rounded,
                    color: AppColors.rose,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryTile(
                    label: 'Income this month',
                    value: formatMoney(
                      dashboard?.incomeReceivedMinor ?? 0,
                      currency: controller.currencyCode,
                    ),
                    icon: Icons.north_east_rounded,
                    color: AppColors.emerald,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (filtered.isEmpty)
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
                      Icons.receipt_long_outlined,
                      size: 32,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      controller.transactions.isEmpty
                          ? 'No transactions yet'
                          : 'Nothing matches this filter',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (controller.transactions.isEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Use the quick-add button to record the first one.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              )
            else
              for (final entry in grouped.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    entry.key,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(bottom: 22),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      for (var index = 0; index < entry.value.length; index++) ...[
                        if (index > 0)
                          Divider(height: 1, color: scheme.outlineVariant),
                        _LedgerRow(
                          transaction: entry.value[index],
                          controller: controller,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            if (dashboard != null && dashboard.pendingTransactions > 0)
              Text(
                '${dashboard.pendingTransactions} pending transaction${dashboard.pendingTransactions == 1 ? '' : 's'} awaiting review',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({required this.transaction, required this.controller});

  final TransactionItem transaction;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final category = controller.categoryName(transaction.category);
    final account = controller.accountName(transaction.account);
    final positive = transaction.isIncome;
    final color = transaction.isPending
        ? AppColors.amber
        : positive
            ? AppColors.emerald
            : AppColors.rose;
    final title = transaction.merchant.isNotEmpty
        ? transaction.merchant
        : category.isNotEmpty
            ? category
            : positive
                ? 'Income'
                : 'Expense';
    final subtitle = [
      if (category.isNotEmpty) category,
      if (account.isNotEmpty) account,
      if (transaction.source.isNotEmpty && transaction.source != 'manual')
        transaction.source,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              transaction.isPending
                  ? Icons.pending_actions_rounded
                  : positive
                      ? Icons.south_west_rounded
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (transaction.isPending) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.amber.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'PENDING',
                          style: TextStyle(
                            color: AppColors.amber,
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ],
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
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${positive ? '+' : '-'}${formatMoney(transaction.amountMinor, currency: controller.currencyCode)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: positive ? AppColors.emerald : scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                relativeDay(transaction.occurredAt),
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
