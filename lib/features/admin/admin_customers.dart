import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';
import 'admin_common.dart';
import 'admin_dashboard.dart';
import 'admin_orders.dart';

class AdminCustomersSection extends StatefulWidget {
  const AdminCustomersSection({super.key});

  @override
  State<AdminCustomersSection> createState() => _AdminCustomersSectionState();
}

class _AdminCustomersSectionState extends State<AdminCustomersSection> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final orders = context.watch<OrdersController>();
    final q = _q.trim().toLowerCase();
    final users = auth.users
        .where((u) => q.isEmpty || u.name.toLowerCase().contains(q) || u.email.contains(q) || u.phone.contains(q))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return Column(children: [
      AdminSearch(hint: 'Name, email or phone', onChanged: (v) => setState(() => _q = v)),
      Expanded(
        child: users.isEmpty
            ? const EmptyState(icon: LucideIcons.users, title: 'No users found', message: 'Try a different search.')
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: Gap.xxl),
                itemCount: users.length,
                itemBuilder: (_, i) {
                  final u = users[i];
                  final n = orders.forUser(u.id).length;
                  return ListTile(
                    onTap: () => push(context, AdminCustomerDetailScreen(userId: u.id)),
                    leading: CircleAvatar(backgroundColor: context.colors.subtle, child: Text(u.initials, style: context.text.titleSmall)),
                    title: Row(children: [
                      Flexible(child: Text(u.name, overflow: TextOverflow.ellipsis)),
                      if (u.isAdmin) ...[const SizedBox(width: 6), Pill('Admin', color: context.colors.info)],
                      if (u.blocked) ...[const SizedBox(width: 6), Pill('Blocked', color: context.scheme.error)],
                    ]),
                    subtitle: Text(u.email, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text('$n orders', style: context.text.bodySmall),
                  );
                },
              ),
      ),
    ]);
  }
}

class AdminCustomerDetailScreen extends StatelessWidget {
  final String userId;
  const AdminCustomerDetailScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final u = auth.userById(userId);
    if (u == null) {
      return const AdminPage(title: 'Customer', body: EmptyState(icon: LucideIcons.users, title: 'User not found', message: 'This account no longer exists.'));
    }
    final orders = context.watch<OrdersController>().forUser(u.id);
    final spend = orders.where(countsAsSale).fold(0, (s, o) => s + o.total);
    final isSelf = auth.current?.id == u.id;
    return AdminPage(
      title: u.name,
      body: ListView(
        padding: const EdgeInsets.only(bottom: Gap.xxl),
        children: [
          const SizedBox(height: Gap.lg),
          Panel(
            child: Row(children: [
              CircleAvatar(radius: 26, backgroundColor: context.colors.subtle, child: Text(u.initials, style: context.text.titleMedium)),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.name, style: context.text.titleMedium),
                  Text(u.email, style: context.text.bodySmall),
                  if (u.phone.isNotEmpty) Text(u.phone, style: context.text.bodySmall),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, children: [
                    Pill(u.isAdmin ? 'Admin' : 'Customer', color: u.isAdmin ? context.colors.info : context.colors.muted),
                    Pill(u.blocked ? 'Blocked' : 'Active', color: u.blocked ? context.scheme.error : context.colors.success),
                  ]),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: Gap.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            child: Row(children: [
              Expanded(child: StatTile(label: 'Orders', value: '${orders.length}', icon: LucideIcons.package)),
              const SizedBox(width: Gap.md),
              Expanded(child: StatTile(label: 'Total spend', value: money(spend), icon: LucideIcons.banknote)),
            ]),
          ),
          const AdminLabel('Account'),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: Gap.xs),
            child: Column(children: [
              KVTile('Member since', dateShort(u.createdAt)),
              SwitchListTile(
                title: const Text('Block account'),
                subtitle: Text(isSelf ? 'You cannot block yourself' : 'Blocked users cannot sign in'),
                value: u.blocked,
                onChanged: isSelf
                    ? null
                    : (v) => adminRun(context, () => auth.setBlocked(u.id, v), success: v ? '${u.name} blocked' : '${u.name} unblocked'),
              ),
              SwitchListTile(
                title: const Text('Admin access'),
                subtitle: Text(isSelf ? 'You cannot change your own role' : 'Admins can open this console'),
                value: u.isAdmin,
                onChanged: isSelf
                    ? null
                    : (v) async {
                        final ok = await confirm(context,
                            title: v ? 'Grant admin access?' : 'Remove admin access?',
                            message: v ? '${u.name} will be able to manage orders, products and users.' : null,
                            confirmLabel: v ? 'Grant' : 'Remove',
                            destructive: !v);
                        if (ok && context.mounted) {
                          adminRun(context, () => auth.setRole(u.id, v ? Role.admin : Role.customer), success: 'Role updated');
                        }
                      },
              ),
            ]),
          ),
          AdminLabel('Addresses (${u.addresses.length})'),
          if (u.addresses.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(horizontal: Gap.lg), child: Text('No saved addresses', style: context.text.bodySmall))
          else
            Panel(
              padding: const EdgeInsets.symmetric(vertical: Gap.xs),
              child: Column(children: [
                for (final a in u.addresses)
                  ListTile(
                    leading: const Icon(LucideIcons.mapPin, size: 18),
                    title: Text('${a.label}${a.isDefault ? ' · Default' : ''}'),
                    subtitle: Text('${a.name}, ${a.phone}\n${a.full}'),
                    isThreeLine: true,
                  ),
              ]),
            ),
          AdminLabel('Orders (${orders.length})'),
          if (orders.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(horizontal: Gap.lg), child: Text('No orders yet', style: context.text.bodySmall))
          else
            for (final o in orders) AdminOrderTile(o),
        ],
      ),
    );
  }
}

class KVTile extends StatelessWidget {
  final String k, v;
  const KVTile(this.k, this.v, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
        child: KV(k, v),
      );
}
