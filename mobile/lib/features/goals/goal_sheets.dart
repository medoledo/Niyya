import 'package:material_ui/material_ui.dart';

import '../../core/format/input_amount.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';

Future<void> showAddGoalSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _AddGoalSheet(),
  );
}

Future<void> showContributeSheet(BuildContext context, Goal goal) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ContributeSheet(goal: goal),
  );
}

Future<void> showAffordabilitySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _AffordabilitySheet(),
  );
}

class _AddGoalSheet extends StatefulWidget {
  const _AddGoalSheet();

  @override
  State<_AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends State<_AddGoalSheet> {
  final _name = TextEditingController();
  final _target = TextEditingController();
  final _date = TextEditingController();
  String _type = 'purchase';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _date.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = AppScope.read(context);
    final target = parseAmountToMinor(_target.text);
    if (_name.text.trim().isEmpty || target == null) {
      setState(() => _error = 'Add a name and a target amount.');
      return;
    }
    DateTime? date;
    if (_date.text.trim().isNotEmpty) {
      date = DateTime.tryParse(_date.text.trim());
      if (date == null) {
        setState(() => _error = 'Use a date like 2027-03-31.');
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await controller.createGoal(
      name: _name.text,
      targetMinor: target,
      goalType: _type,
      targetDate: date,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('New goal', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Give the money a name and a target.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 18),
          _AmountField(
            controller: _target,
            label: 'Target amount (${controller.currencyCode})',
          ),
          const SizedBox(height: 12),
          _TextField(controller: _name, label: 'Goal name'),
          const SizedBox(height: 12),
          Text(
            'Type',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in const [
                ('purchase', 'Purchase'),
                ('emergency', 'Emergency'),
                ('event', 'Event'),
                ('general', 'General'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _type == value,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _type = value),
                  selectedColor: scheme.primaryContainer,
                ),
            ],
          ),
          const SizedBox(height: 12),
          _TextField(
            controller: _date,
            label: 'Target date (optional)',
            hint: '2027-03-31',
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: scheme.error, fontSize: 12),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Create goal'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContributeSheet extends StatefulWidget {
  const _ContributeSheet({required this.goal});

  final Goal goal;

  @override
  State<_ContributeSheet> createState() => _ContributeSheetState();
}

class _ContributeSheetState extends State<_ContributeSheet> {
  final _amount = TextEditingController();
  String _kind = 'deposit';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = AppScope.read(context);
    final amount = parseAmountToMinor(_amount.text);
    if (amount == null) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await controller.contributeToGoal(
      widget.goal.id,
      amountMinor: amount,
      kind: _kind,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final goal = widget.goal;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(goal.name, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            '${formatMoney(goal.savedMinor, currency: controller.currencyCode)} saved of ${formatMoney(goal.targetMinor, currency: controller.currencyCode)}',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 18),
          _KindToggle(
            kind: _kind,
            options: const [('deposit', 'Add money'), ('withdrawal', 'Withdraw')],
            onChanged: (value) => setState(() => _kind = value),
          ),
          const SizedBox(height: 12),
          _AmountField(
            controller: _amount,
            label: 'Amount (${controller.currencyCode})',
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: scheme.error, fontSize: 12)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(_kind == 'deposit' ? 'Add to goal' : 'Withdraw'),
            ),
          ),
        ],
      ),
    );
  }
}

class _AffordabilitySheet extends StatefulWidget {
  const _AffordabilitySheet();

  @override
  State<_AffordabilitySheet> createState() => _AffordabilitySheetState();
}

class _AffordabilitySheetState extends State<_AffordabilitySheet> {
  final _amount = TextEditingController();
  String? _goalId;
  bool _busy = false;
  String? _error;
  AffordabilityResult? _result;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final controller = AppScope.read(context);
    final amount = parseAmountToMinor(_amount.text);
    if (amount == null) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await controller.checkAffordability(
        amount,
        goalId: _goalId,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _result = result;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final goals = controller.goals.where((goal) => goal.status == 'active');
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Can I afford this?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Niyya checks the numbers before you decide.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 18),
          _AmountField(
            controller: _amount,
            label: 'Purchase amount (${controller.currencyCode})',
          ),
          if (goals.isNotEmpty) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              initialValue: _goalId,
              decoration: _decoration(context, 'Check impact on goal (optional)'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All priority goals'),
                ),
                for (final goal in goals)
                  DropdownMenuItem<String?>(
                    value: goal.id,
                    child: Text(goal.name),
                  ),
              ],
              onChanged: (value) => setState(() => _goalId = value),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: scheme.error, fontSize: 12)),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _check,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Check affordability'),
            ),
          ),
          if (_result != null) ...[
            const SizedBox(height: 16),
            _VerdictCard(result: _result!, currency: controller.currencyCode),
          ],
        ],
      ),
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.result, required this.currency});

  final AffordabilityResult result;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (result.verdict) {
      'yes' => ('Yes', AppColors.emerald),
      'yes_with_tradeoff' => ('Yes, with a tradeoff', AppColors.amber),
      'wait' => ('Wait', AppColors.amber),
      _ => ('No', AppColors.rose),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                formatMoney(result.amountMinor, currency: currency),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            result.headline,
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 10),
          for (final reason in result.reasons.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: color)),
                  Expanded(
                    child: Text(
                      reason,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _MiniMetric(
                  label: 'Safe now',
                  value: formatMoney(
                    result.safeToSpendBeforeMinor,
                    currency: currency,
                  ),
                ),
              ),
              Expanded(
                child: _MiniMetric(
                  label: 'Safe after',
                  value: formatMoney(
                    result.safeToSpendAfterMinor,
                    currency: currency,
                  ),
                ),
              ),
              Expanded(
                child: _MiniMetric(
                  label: 'Daily after',
                  value: formatMoney(
                    result.dailySafeAfterMinor,
                    currency: currency,
                  ),
                ),
              ),
            ],
          ),
          if (result.goalImpacts.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final impact in result.goalImpacts.where(
              (item) => item.estimatedDelayDays != null,
            ))
              Text(
                '${impact.name}: about ${impact.estimatedDelayDays} days slower',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
          ],
          if (result.alternative.weeksToAfford > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Alternative: save ${formatMoney(result.alternative.savePerWeekMinor, currency: currency)}/week for ${result.alternative.weeksToAfford} weeks.',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
          if (result.coolingOff.recommended) ...[
            const SizedBox(height: 8),
            Text(
              'Cooling-off: wait ${result.coolingOff.hours}h before deciding.',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _KindToggle extends StatelessWidget {
  const _KindToggle({
    required this.kind,
    required this.options,
    required this.onChanged,
  });

  final String kind;
  final List<(String, String)> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            GestureDetector(
              onTap: () => onChanged(option.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: kind == option.$1 ? scheme.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  option.$2,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: kind == option.$1
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TextField extends StatelessWidget {
  const _TextField({
    required this.controller,
    required this.label,
    this.hint,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: _decoration(context, label).copyWith(hintText: hint),
    );
  }
}

class _AmountField extends StatelessWidget {
  const _AmountField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _decoration(context, label),
    );
  }
}

InputDecoration _decoration(BuildContext context, String label) {
  final scheme = Theme.of(context).colorScheme;
  return InputDecoration(
    labelText: label,
    filled: true,
    fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: scheme.outlineVariant),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.emerald, width: 1.4),
    ),
  );
}
