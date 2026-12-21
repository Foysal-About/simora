import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';
import 'admin_categories.dart';
import 'admin_common.dart';
import 'admin_coupons.dart';
import 'admin_customers.dart';
import 'admin_dashboard.dart';
import 'admin_delivery.dart';
import 'admin_notifications.dart';
import 'admin_orders.dart';
import 'admin_payments.dart';
import 'admin_products.dart';

enum AdminSection {
  dashboard('Dashboard', LucideIcons.layoutDashboard),
  orders('Orders', LucideIcons.package),
  delivery('Delivery automation', LucideIcons.truck),
  products('Products & inventory', LucideIcons.boxes),
  categories('Categories', LucideIcons.folderTree),
  customers('Customers', LucideIcons.users),
  payments('Payments & refunds', LucideIcons.wallet),
  coupons('Coupons', LucideIcons.ticket),
  notifications('Notifications', LucideIcons.megaphone);

  final String label;
  final IconData icon;
  const AdminSection(this.label, this.icon);
}

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  AdminSection _section = AdminSection.dashboard;

  void _go(AdminSection s) => setState(() => _section = s);

  Widget _body() => switch (_section) {
        AdminSection.dashboard => AdminDashboard(onGo: _go),
        AdminSection.orders => const AdminOrdersSection(),
        AdminSection.delivery => const AdminDeliverySection(),
        AdminSection.products => const AdminProductsSection(),
        AdminSection.categories => const AdminCategoriesSection(),
        AdminSection.customers => const AdminCustomersSection(),
        AdminSection.payments => const AdminPaymentsSection(),
        AdminSection.coupons => const AdminCouponsSection(),
        AdminSection.notifications => const AdminNotificationsSection(),
      };

  Future<void> _reset() async {
    Navigator.pop(context); // close drawer
    final ok = await confirm(
      context,
      title: 'Reset demo data?',
      message: 'This permanently deletes all accounts, orders, payments, notifications and catalog edits on this device, '
          'then restores the original demo data. You will be signed out.',
      confirmLabel: 'Reset everything',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await resetDemoData(context);
    nav.popUntil((r) => r.isFirst);
    messenger.showSnackBar(const SnackBar(content: Text('Demo data has been reset')));
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.select<AuthController, bool>((a) => a.isAdmin);
    final user = context.select<AuthController, String>((a) => a.current?.name ?? '');
    if (!isAdmin) {
      return Scaffold(appBar: AppBar(title: const Text('Simora Admin')), body: const AdminGuard(child: SizedBox()));
    }
    return PopScope(
      canPop: _section == AdminSection.dashboard,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(AdminSection.dashboard);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_section == AdminSection.dashboard ? 'Simora Admin' : _section.label),
              if (_section == AdminSection.dashboard) Text('Signed in as $user', style: context.text.bodySmall),
            ],
          ),
        ),
        drawer: NavigationDrawer(
          selectedIndex: _section.index,
          onDestinationSelected: (i) {
            Navigator.pop(context);
            _go(AdminSection.values[i]);
          },
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, Gap.lg, Gap.lg, Gap.md),
              child: Row(children: [
                const Icon(LucideIcons.shieldCheck, size: 20),
                const SizedBox(width: Gap.sm),
                Text('Simora Admin', style: context.text.titleMedium),
              ]),
            ),
            for (final s in AdminSection.values) NavigationDrawerDestination(icon: Icon(s.icon, size: 20), label: Text(s.label)),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 28, vertical: Gap.sm), child: Divider()),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 28),
              leading: Icon(LucideIcons.rotateCcw, size: 20, color: context.scheme.error),
              title: Text('Reset demo data', style: TextStyle(color: context.scheme.error)),
              onTap: _reset,
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 28),
              leading: const Icon(LucideIcons.logOut, size: 20),
              title: const Text('Exit admin'),
              onTap: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
            ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: KeyedSubtree(key: ValueKey(_section), child: _body()),
        ),
      ),
    );
  }
}
