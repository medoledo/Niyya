import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _accountName = TextEditingController(text: 'Cash');
  final _opening = TextEditingController(text: '0');
  final _incomeName = TextEditingController(text: 'Monthly allowance');
  final _income = TextEditingController(text: '3000');
  final _fun = TextEditingController(text: '400');
  final _goal = TextEditingController(text: '3000');
  final _savings = TextEditingController(text: '10');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _accountName.dispose();
    _opening.dispose();
    _incomeName.dispose();
    _income.dispose();
    _fun.dispose();
    _goal.dispose();
    _savings.dispose();
    super.dispose();
  }

  int _minor(String value) {
    final parsed = double.tryParse(value.replaceAll(',', '').trim());
    if (parsed == null || parsed < 0) return 0;
    return (parsed * 100).round();
  }

  Future<void> _submit() async {
    final controller = AppScope.read(context);
    if (_minor(_income.text) <= 0) {
      setState(() => _error = 'Add the income you can rely on.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await controller.createStarterPlan(
      accountName: _accountName.text,
      openingBalanceMinor: _minor(_opening.text),
      incomeName: _incomeName.text,
      incomeAmountMinor: _minor(_income.text),
      funEnvelopeMinor: _minor(_fun.text),
      goalTargetMinor: _minor(_goal.text),
      savingsRate: double.tryParse(_savings.text.trim()) ?? 0,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final currency = controller.currencyCode;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.emerald, AppColors.mint],
                      ),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Center(
                      child: Text(
                        'N',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Niyya',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              Text(
                'Build your starter plan.',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Four numbers make the engine useful. Everything stays editable.',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              _SetupCard(
                title: 'Cash on hand',
                subtitle: 'Where your money lives today.',
                children: [
                  _Field(
                    controller: _accountName,
                    label: 'Account name',
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    controller: _opening,
                    label: 'Starting cash ($currency)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SetupCard(
                title: 'Reliable income',
                subtitle: 'Only guaranteed money powers the baseline plan.',
                children: [
                  _Field(
                    controller: _incomeName,
                    label: 'Income name',
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    controller: _income,
                    label: 'Monthly amount ($currency)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SetupCard(
                title: 'Spending pace',
                subtitle: 'Your weekly fun envelope is the guilt-free spending number.',
                children: [
                  _Field(
                    controller: _fun,
                    label: 'Weekly fun budget ($currency)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    controller: _savings,
                    label: 'Minimum savings rate (%)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SetupCard(
                title: 'Safety goal',
                subtitle: 'The first thing Niyya protects.',
                children: [
                  _Field(
                    controller: _goal,
                    label: 'Emergency buffer target ($currency)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: scheme.onErrorContainer,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Create my plan'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _busy ? null : controller.skipSetup,
                  child: const Text('Skip for now'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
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
      ),
    );
  }
}
