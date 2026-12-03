import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../activity/activity_screen.dart';
import '../goals/goals_screen.dart';
import '../home/home_screen.dart';
import '../quick_add/quick_add_sheet.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final screens = [
      HomeScreen(
        onOpenActivity: () => setState(() => _index = 1),
        onOpenGoals: () => setState(() => _index = 2),
        onOpenReports: () => setState(() => _index = 3),
        onOpenSettings: () => setState(() => _index = 4),
      ),
      const ActivityScreen(),
      const GoalsScreen(),
      const ReportsScreen(),
      const SettingsScreen(),
    ];
    return Scaffold(
      body: Column(
        children: [
          if (controller.offline) const _OfflineBanner(),
          if (controller.refreshing)
            const LinearProgressIndicator(
              minHeight: 2,
              color: AppColors.emerald,
              backgroundColor: Colors.transparent,
            ),
          Expanded(
            child: IndexedStack(index: _index, children: screens),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showQuickAddSheet(context),
        tooltip: 'Quick add',
        backgroundColor: AppColors.emerald,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag_rounded),
            label: 'Goals',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome_rounded),
            label: 'Insights',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final pending = controller.outboxCount;
    final last = controller.lastSyncedAt;
    final suffix = pending > 0
        ? ' · $pending queued'
        : last != null
            ? ' · cached ${_time(last)}'
            : '';
    return Material(
      color: AppColors.amber.withValues(alpha: 0.14),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 16,
                color: AppColors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Offline$suffix. Pull to refresh when the server is reachable.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _time(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
