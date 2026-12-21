import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/theme.dart';
import '../../services/order_alerts.dart';
import '../../state/settings_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/common.dart';
import 'account_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _reset(BuildContext context) async {
    final ok = await confirm(
      context,
      title: 'Reset demo data?',
      message: 'This deletes all accounts, orders, carts and catalog changes on this device and restores the original demo data. You will be signed out.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await resetDemoData(context);
    nav.popUntil((r) => r.isFirst);
    messenger.showSnackBar(const SnackBar(content: Text('Demo data has been reset')));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final hasRecent = context.select<ShoppingController, bool>((s) => s.recentlyViewed.isNotEmpty);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Gap.xxl),
        children: [
          const _Label('Appearance'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, icon: Icon(LucideIcons.monitor, size: 16), label: Text('System')),
                ButtonSegment(value: ThemeMode.light, icon: Icon(LucideIcons.sun, size: 16), label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(LucideIcons.moon, size: 16), label: Text('Dark')),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (s) {
                haptic(context);
                settings.setThemeMode(s.first);
              },
            ),
          ),
          const _Label('General'),
          SwitchListTile(
            secondary: const Icon(LucideIcons.vibrate, size: 20),
            title: const Text('Haptic feedback'),
            subtitle: const Text('Subtle vibration on taps'),
            value: settings.haptics,
            onChanged: (v) {
              settings.setHaptics(v);
              if (v) haptic(context);
            },
          ),
          SwitchListTile(
            secondary: const Icon(LucideIcons.bellRing, size: 20),
            title: const Text('Order notifications'),
            subtitle: const Text('Alerts for simulated delivery updates, even when the app is closed'),
            value: settings.orderAlerts,
            onChanged: (v) async {
              haptic(context);
              settings.setOrderAlerts(v);
              if (!v) return;
              final granted = await context.read<OrderAlerts>().requestPermission();
              if (!granted && context.mounted) toast(context, 'Enable notifications for Simora in system settings');
            },
          ),
          ListTile(
            leading: const Icon(LucideIcons.search, size: 20),
            title: const Text('Clear search history'),
            subtitle: Text(settings.recentSearches.isEmpty ? 'No recent searches' : '${settings.recentSearches.length} recent searches'),
            enabled: settings.recentSearches.isNotEmpty,
            onTap: () {
              settings.clearSearches();
              toast(context, 'Search history cleared');
            },
          ),
          ListTile(
            leading: const Icon(LucideIcons.history, size: 20),
            title: const Text('Clear recently viewed'),
            enabled: hasRecent,
            onTap: () {
              context.read<ShoppingController>().clearRecent();
              toast(context, 'Recently viewed cleared');
            },
          ),
          const _Label('About'),
          ListTile(
            leading: const Icon(LucideIcons.info, size: 20),
            title: const Text('About Simora'),
            subtitle: const Text('What\'s simulated, demo accounts'),
            trailing: Icon(LucideIcons.chevronRight, size: 16, color: context.colors.muted),
            onTap: () => showAboutSheet(context),
          ),
          const _Label('Demo'),
          ListTile(
            leading: Icon(LucideIcons.rotateCcw, size: 20, color: context.scheme.error),
            title: Text('Reset demo data', style: TextStyle(color: context.scheme.error)),
            subtitle: const Text('Restore products, orders and accounts'),
            onTap: () => _reset(context),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.lg, Gap.sm),
        child: Text(text.toUpperCase(), style: context.text.labelSmall?.copyWith(color: context.colors.muted, letterSpacing: .8)),
      );
}
