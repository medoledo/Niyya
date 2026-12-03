import 'package:material_ui/material_ui.dart';

import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';

Future<void> showQuickAddSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const QuickAddSheet(),
  );
}

class QuickAddSheet extends StatefulWidget {
  const QuickAddSheet({super.key});

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  String _amount = '';
  String _kind = 'expense';
  String? _accountId;
  String? _categoryId;
  String? _envelopeId;
  bool _saving = false;

  int get _minor {
    final value = double.tryParse(_amount);
    if (value == null) return 0;
    return (value * 100).round();
  }

  void _append(String value) {
    setState(() {
      if (value == '.' && _amount.contains('.')) return;
      if (_amount.contains('.') && _amount.split('.').last.length >= 2) return;
      if (_amount.length >= 9) return;
      if (_amount == '0' && value != '.') {
        _amount = value;
      } else {
        _amount += value;
      }
    });
  }

  void _backspace() {
    if (_amount.isEmpty) return;
    setState(() => _amount = _amount.substring(0, _amount.length - 1));
  }

  Future<void> _save() async {
    final controller = AppScope.read(context);
    final accounts = _activeAccounts(controller.accounts);
    final accountId = _accountId ?? (accounts.isEmpty ? null : accounts.first.id);
    if (_minor <= 0 || accountId == null) return;

    final categories = _activeCategories(controller.categories);
    final category = _categoryId ??
        (categories.isEmpty ? null : categories.first.id);

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final result = await controller.addTransaction({
      'account': accountId,
      'kind': _kind,
      'amount_minor': _minor,
      'source': 'manual',
      'status': 'confirmed',
      'category': ?category,
      if (_kind == 'expense') 'envelope': ?_envelopeId,
      if (_kind == 'income') 'income_type': 'other',
    });

    if (!mounted) return;
    setState(() => _saving = false);
    if (!result.isSuccess) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(result.error ?? 'Could not save the transaction.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.queued
              ? 'Saved offline. It will sync when the server is back.'
              : '${formatMoney(_minor, currency: controller.currencyCode)} added.',
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  List<AccountItem> _activeAccounts(List<AccountItem> accounts) =>
      accounts.where((account) => !account.isArchived).toList();

  List<CategoryItem> _activeCategories(List<CategoryItem> categories) =>
      categories.where((category) => category.kind == _kind).toList();

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final accounts = _activeAccounts(controller.accounts);
    final categories = _activeCategories(controller.categories);
    final envelopes = controller.dashboard?.envelopes ?? const <EnvelopeSummary>[];
    final accountId = _accountId ?? (accounts.isEmpty ? null : accounts.first.id);
    final categoryId = categories.any((category) => category.id == _categoryId)
        ? _categoryId
        : (categories.isEmpty ? null : categories.first.id);
    final envelopeId =
        envelopes.any((envelope) => envelope.id == _envelopeId)
            ? _envelopeId
            : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Quick add', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              _KindToggle(
                kind: _kind,
                onChanged: (value) => setState(() {
                  _kind = value;
                  _categoryId = null;
                  _envelopeId = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              formatMoney(_minor, currency: controller.currencyCode),
              style: TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
                color: _minor > 0 ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (accounts.isEmpty)
            _Notice(
              icon: Icons.account_balance_wallet_outlined,
              text: 'Create a cash account first. Open Settings or finish setup.',
            )
          else ...[
            if (categories.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in categories)
                    ChoiceChip(
                      label: Text(category.name),
                      selected: categoryId == category.id,
                      showCheckmark: false,
                      onSelected: (_) =>
                          setState(() => _categoryId = category.id),
                      selectedColor: scheme.primaryContainer,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: categoryId == category.id
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                      side: BorderSide(color: scheme.outlineVariant),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: accountId,
              decoration: _fieldDecoration(context, 'Account'),
              items: [
                for (final account in accounts)
                  DropdownMenuItem(value: account.id, child: Text(account.name)),
              ],
              onChanged: (value) => setState(() => _accountId = value),
            ),
            if (_kind == 'expense' && envelopes.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: envelopeId,
                decoration: _fieldDecoration(context, 'Envelope (optional)'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('No envelope'),
                  ),
                  for (final envelope in envelopes)
                    DropdownMenuItem<String?>(
                      value: envelope.id,
                      child: Text('${envelope.name} · ${envelope.period}'),
                    ),
                ],
                onChanged: (value) => setState(() => _envelopeId = value),
              ),
            ],
            const SizedBox(height: 16),
            _Keypad(onDigit: _append, onBackspace: _backspace),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _minor > 0 && !_saving ? _save : null,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _minor > 0
                            ? 'Add ${formatMoney(_minor, currency: controller.currencyCode)}'
                            : 'Enter an amount',
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration(BuildContext context, String label) {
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
}

class _KindToggle extends StatelessWidget {
  const _KindToggle({required this.kind, required this.onChanged});

  final String kind;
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
          for (final option in const [
            ('expense', 'Expense'),
            ('income', 'Income'),
          ])
            GestureDetector(
              onTap: () => onChanged(option.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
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

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: scheme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit, required this.onBackspace});

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0'];
    final scheme = Theme.of(context).colorScheme;

    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.45,
      children: [
        for (final key in keys)
          Material(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onDigit(key),
              child: Center(
                child: Text(
                  key,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        Material(
          color: scheme.errorContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onBackspace,
            child: Icon(
              Icons.backspace_outlined,
              color: scheme.onErrorContainer,
            ),
          ),
        ),
      ],
    );
  }
}
