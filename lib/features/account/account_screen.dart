import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/loyalty.dart';
import '../../state/notifications_controller.dart';
import '../../state/orders_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/common.dart';
import '../admin/admin_shell.dart';
import '../auth/login_screen.dart';
import '../compare/compare_screen.dart';
import '../notifications/notifications_screen.dart';
import '../offers/offers_screen.dart';
import '../rewards/rewards_screen.dart';
import 'address_screens.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'shopping_history_screen.dart';
import 'transactions_screen.dart';
import 'wishlist_screen.dart';

const appVersion = '1.0.0';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final user = auth.current;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: EdgeInsets.only(bottom: Gap.xxl + MediaQuery.paddingOf(context).bottom),
        children: [
          if (user == null) const _SignedOutHeader() else _ProfileHeader(user: user),
          if (user != null) ...[
            const SizedBox(height: Gap.lg),
            _OrderShortcuts(userId: user.id),
            if (user.isAdmin) ...[
              const SizedBox(height: Gap.lg),
              Panel(
                color: context.scheme.primary,
                onTap: () => push(context, const AdminShell()),
                child: Row(
                  children: [
                    Icon(LucideIcons.shieldCheck, color: context.scheme.onPrimary),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Admin console', style: context.text.titleSmall?.copyWith(color: context.scheme.onPrimary)),
                          Text('Products, orders, deliveries & analytics',
                              style: context.text.bodySmall?.copyWith(color: context.scheme.onPrimary.withValues(alpha: .7))),
                        ],
                      ),
                    ),
                    Icon(LucideIcons.chevronRight, size: 18, color: context.scheme.onPrimary),
                  ],
                ),
              ),
            ],
            const _SectionLabel('Rewards'),
            _Group(children: [
              _Tile(
                icon: LucideIcons.award,
                title: 'Simora Rewards',
                trailing: Text('${user.points} pts', style: context.text.bodySmall),
                onTap: () => push(context, const RewardsScreen()),
              ),
              _Tile(icon: LucideIcons.chartColumn, title: 'Shopping history', onTap: () => push(context, const ShoppingHistoryScreen())),
            ]),
            const _SectionLabel('Shopping'),
            _Group(children: [
              _Tile(
                icon: LucideIcons.heart,
                title: 'Wishlist',
                trailing: _count(context, context.select<ShoppingController, int>((s) => s.wishlist.length)),
                onTap: () => push(context, const WishlistScreen()),
              ),
              _Tile(icon: LucideIcons.history, title: 'Recently viewed', onTap: () => push(context, const RecentlyViewedScreen())),
              _Tile(
                icon: LucideIcons.mapPin,
                title: 'Addresses',
                trailing: _count(context, user.addresses.length),
                onTap: () => push(context, const AddressListScreen()),
              ),
              _Tile(icon: LucideIcons.receipt, title: 'Payment history', onTap: () => push(context, const TransactionsScreen())),
              _Tile(
                icon: LucideIcons.bell,
                title: 'Notifications',
                trailing: Builder(builder: (context) {
                  final n = context.select<NotificationsController, int>((c) => c.unreadCount(user.id));
                  return n == 0 ? const SizedBox.shrink() : Badge(label: Text('$n'));
                }),
                onTap: () => push(context, const NotificationsScreen()),
              ),
            ]),
          ],
          const _SectionLabel('Discover'),
          _Group(children: [
            _Tile(icon: LucideIcons.ticketPercent, title: 'Offers & coupons', onTap: () => push(context, const OffersScreen())),
            _Tile(
              icon: LucideIcons.gitCompareArrows,
              title: 'Compare products',
              trailing: _count(context, context.select<ShoppingController, int>((s) => s.compare.length)),
              onTap: () => push(context, const CompareScreen()),
            ),
          ]),
          const _SectionLabel('Preferences'),
          _Group(children: [
            _Tile(icon: LucideIcons.settings, title: 'Settings', onTap: () => push(context, const SettingsScreen())),
            _Tile(icon: LucideIcons.info, title: 'About Simora', onTap: () => showAboutSheet(context)),
          ]),
          if (user != null) ...[
            const SizedBox(height: Gap.lg),
            _Group(children: [
              _Tile(
                icon: LucideIcons.logOut,
                title: 'Sign out',
                destructive: true,
                showChevron: false,
                onTap: () async {
                  final ok = await confirm(context, title: 'Sign out?', message: 'Your cart and wishlist stay on this device.', confirmLabel: 'Sign out', destructive: true);
                  if (ok && context.mounted) {
                    context.read<AuthController>().logout();
                    toast(context, 'Signed out');
                  }
                },
              ),
            ]),
          ],
          const SizedBox(height: Gap.xl),
          Center(child: Text('Simora v$appVersion', style: context.text.bodySmall)),
          const SizedBox(height: Gap.xs),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: Text('Demo marketplace — payments and deliveries are simulated', style: context.text.bodySmall, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }

  static Widget? _count(BuildContext context, int n) => n == 0 ? null : Text('$n', style: context.text.bodySmall);
}

/// Shared with SettingsScreen.
void showAboutSheet(BuildContext context) => showAppSheet(
      context,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('About Simora', style: c.text.titleMedium),
              const SizedBox(height: Gap.sm),
              Text(
                'Simora is a demo marketplace. Browse real-looking products, place orders and follow the full delivery journey.',
                style: c.text.bodyMedium,
              ),
              const SizedBox(height: Gap.md),
              const SimulatedNote(
                'Simulated: card, bKash and Nagad payments, refunds, couriers, tracking IDs, delivery OTPs and status updates. '
                'No real money moves and nothing is shipped.',
                margin: EdgeInsets.zero,
              ),
              const SizedBox(height: Gap.lg),
              Text('Demo accounts', style: c.text.titleSmall),
              const SizedBox(height: Gap.xs),
              const KV('Customer', '$demoCustomerEmail / $demoPassword'),
              const KV('Admin', '$demoAdminEmail / $adminPassword'),
              const SizedBox(height: Gap.md),
              Text('Version $appVersion', style: c.text.bodySmall),
            ],
          ),
        ),
      ),
    );

class _SignedOutHeader extends StatelessWidget {
  const _SignedOutHeader();

  @override
  Widget build(BuildContext context) => Panel(
        margin: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 0),
        padding: const EdgeInsets.all(Gap.xl),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: context.colors.subtle, shape: BoxShape.circle),
              child: Icon(LucideIcons.user, color: context.colors.muted, size: 28),
            ),
            const SizedBox(height: Gap.md),
            Text('Welcome to Simora', style: context.text.titleMedium),
            const SizedBox(height: Gap.xs),
            Text('Sign in to place orders, track deliveries and see your history.',
                style: context.text.bodyMedium?.copyWith(color: context.colors.muted), textAlign: TextAlign.center),
            const SizedBox(height: Gap.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => push(context, const LoginScreen()), child: const Text('Sign in / Create account')),
            ),
          ],
        ),
      );
}

class _ProfileHeader extends StatelessWidget {
  final AppUser user;
  const _ProfileHeader({required this.user});

  @override
  Widget build(BuildContext context) => Panel(
        margin: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 0),
        onTap: () => push(context, const ProfileScreen()),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: context.scheme.primary,
              child: Text(user.initials, style: TextStyle(color: context.scheme.onPrimary, fontWeight: FontWeight.w700, fontSize: 18)),
            ),
            const SizedBox(width: Gap.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text(user.name, style: context.text.titleMedium, overflow: TextOverflow.ellipsis)),
                      if (user.isAdmin) ...[const SizedBox(width: Gap.sm), Pill('Admin', color: context.colors.info)],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(user.email, style: context.text.bodySmall, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: Gap.sm),
                  InkWell(
                    borderRadius: BorderRadius.circular(100),
                    onTap: () => push(context, const RewardsScreen()),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Pill(tierFor(user.lifetimePoints).label, color: context.colors.warning, icon: LucideIcons.award),
                        const SizedBox(width: Gap.sm),
                        Flexible(
                          child: Text('${user.points} pts',
                              style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: context.scheme.onSurface),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => push(context, const ProfileScreen()),
              icon: const Icon(LucideIcons.pencil, size: 14),
              label: const Text('Edit'),
            ),
          ],
        ),
      );
}

class _OrderShortcuts extends StatelessWidget {
  final String userId;
  const _OrderShortcuts({required this.userId});

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrdersController>().forUser(userId);
    int count(Set<OrderStatus> s) => orders.where((o) => s.contains(o.status)).length;
    final items = [
      (LucideIcons.package, 'Processing', count({OrderStatus.placed, OrderStatus.confirmed, OrderStatus.processing, OrderStatus.packed})),
      (LucideIcons.truck, 'Shipped', count({OrderStatus.shipped, OrderStatus.inTransit, OrderStatus.outForDelivery, OrderStatus.deliveryFailed})),
      (LucideIcons.packageCheck, 'Delivered', count({OrderStatus.delivered})),
      (LucideIcons.undo2, 'Returns', count({OrderStatus.returnRequested, OrderStatus.returned, OrderStatus.refunded})),
    ];
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: Gap.md, horizontal: Gap.xs),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.md),
            child: Row(
              children: [
                Expanded(child: Text('My orders', style: context.text.titleSmall)),
                TextButton(
                  onPressed: () => context.read<ShellTab>().go(ShellTab.orders),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [Text('View all'), Icon(LucideIcons.chevronRight, size: 16)]),
                ),
              ],
            ),
          ),
          Row(
            children: [
              for (final (icon, label, n) in items)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Gap.radiusSm),
                    onTap: () => context.read<ShellTab>().go(ShellTab.orders),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                      child: Column(
                        children: [
                          Badge(isLabelVisible: n > 0, label: Text('$n'), child: Icon(icon, size: 22)),
                          const SizedBox(height: 6),
                          Text(label, style: context.text.bodySmall?.copyWith(color: context.scheme.onSurface), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.lg, Gap.sm),
        child: Text(text.toUpperCase(), style: context.text.labelSmall?.copyWith(color: context.colors.muted, letterSpacing: .8)),
      );
}

/// Bordered group of tiles with dividers.
class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});

  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(indent: 52),
              children[i],
            ],
          ],
        ),
      );
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final VoidCallback onTap;
  final bool destructive;
  final bool showChevron;

  const _Tile({required this.icon, required this.title, required this.onTap, this.trailing, this.destructive = false, this.showChevron = true});

  @override
  Widget build(BuildContext context) {
    final color = destructive ? context.scheme.error : null;
    return ListTile(
      leading: Icon(icon, size: 20, color: color),
      title: Text(title, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w500, color: color)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?trailing,
          if (showChevron) ...[const SizedBox(width: Gap.sm), Icon(LucideIcons.chevronRight, size: 16, color: context.colors.muted)],
        ],
      ),
      onTap: onTap,
    );
  }
}
