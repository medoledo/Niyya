import 'package:material_ui/material_ui.dart';

import '../../core/format/money.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final settings = controller.settings;
    final policy = controller.policy;
    final dashboard = controller.dashboard;
    final currency = controller.currencyCode;
    final buffer = policy?.bufferTargetMinor ?? dashboard?.bufferTargetMinor ?? 0;
    final accounts = controller.accounts.where((account) => !account.isArchived);
    final envelopes = dashboard?.envelopes ?? [];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: () => controller.refreshAll(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
          children: [
            Text('Settings', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.emerald, AppColors.mint],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Center(
                      child: Text(
                        'N',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Personal plan',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${settings?.currencyCode ?? currency} · ${settings?.timezoneName ?? dashboard?.timezoneName ?? '—'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const _SectionLabel('MONEY PLAN'),
            _SettingsGroup(
              children: [
                _SettingsTile(
                  icon: Icons.savings_outlined,
                  title: 'Guaranteed income',
                  subtitle: dashboard == null
                      ? 'Not loaded yet'
                      : '${formatMoney(dashboard.guaranteedIncomeMinor, currency: currency)} / month',
                  onTap: () {},
                ),
                _SettingsTile(
                  icon: Icons.pie_chart_outline_rounded,
                  title: 'Envelopes',
                  subtitle:
                      '${envelopes.length} active · ${envelopes.where((item) => item.kind == 'fun').length} fun',
                  onTap: () {},
                ),
                _SettingsTile(
                  icon: Icons.receipt_long_outlined,
                  title: 'Next commitments',
                  subtitle:
                      '${dashboard?.upcomingCommitments.length ?? 0} in the next 60 days',
                  onTap: () {},
                ),
                _SettingsTile(
                  icon: Icons.tune_rounded,
                  title: 'Policy',
                  subtitle:
                      '${policy?.minimumSavingsRate ?? '—'}% savings · buffer ${formatMoney(buffer, currency: currency)}',
                  onTap: () {},
                ),
                _SettingsTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Accounts',
                  subtitle:
                      '${accounts.length} active · ${formatMoney(dashboard?.liquidBalanceMinor ?? 0, currency: currency)} liquid',
                  onTap: () {},
                ),
              ],
            ),
            const SizedBox(height: 24),
            const _SectionLabel('AI PRIVACY'),
            _SettingsGroup(
              children: [
                _SettingsTile(
                  icon: Icons.auto_awesome_outlined,
                  title: 'Reports',
                  subtitle:
                      '${settings?.aiEnabled == true ? 'Enabled' : 'Disabled'} · aggregates only by design',
                  onTap: () {},
                ),
                _SettingsTile(
                  icon: Icons.document_scanner_outlined,
                  title: 'Receipt images',
                  subtitle:
                      '${settings?.aiAllowReceiptImages == true ? 'Allowed' : 'Off'} · per-feature opt-in',
                  onTap: () {},
                ),
                _SettingsTile(
                  icon: Icons.sms_outlined,
                  title: 'Raw SMS fallback',
                  subtitle:
                      '${settings?.aiAllowSmsText == true ? 'Allowed' : 'Off'} · only when you enable it',
                  onTap: () {},
                ),
              ],
            ),
            const SizedBox(height: 24),
            const _SectionLabel('DATA & SERVER'),
            _SettingsGroup(
              children: [
                _SettingsTile(
                  icon: Icons.dns_outlined,
                  title: 'Server',
                  subtitle: controller.baseUrl,
                  onTap: () {},
                ),
                _SettingsTile(
                  icon: Icons.cloud_sync_outlined,
                  title: 'Plan refresh',
                  subtitle: controller.refreshing
                      ? 'Refreshing…'
                      : controller.offline
                          ? 'Offline · showing cached plan'
                          : 'Up to date',
                  onTap: () => controller.refreshAll(),
                ),
                _SettingsTile(
                  icon: Icons.logout_rounded,
                  title: 'Sign out',
                  subtitle: 'Removes the session from this phone',
                  onTap: () => _confirmLogout(context),
                ),
              ],
            ),
            const SizedBox(height: 26),
            Center(
              child: Text(
                'Niyya 0.3.0 · M4',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final controller = AppScope.read(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out of Niyya?'),
        content: const Text(
          'Your plan stays on the server. Cached data on this phone will be cleared.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.logout();
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 10,
          letterSpacing: 1.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            children[index],
            if (index != children.length - 1)
              Divider(height: 1, color: scheme.outlineVariant),
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5, height: 1.35),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
  }
}
