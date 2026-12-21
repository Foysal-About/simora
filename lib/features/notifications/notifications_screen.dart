import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/notifications_controller.dart';
import '../../widgets/auth_gate.dart';
import '../../widgets/common.dart';
import '../orders/order_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NoticeKind? _kind; // null = all

  static const _filters = [
    (null, 'All'),
    (NoticeKind.order, 'Orders'),
    (NoticeKind.promo, 'Promotions'),
    (NoticeKind.payment, 'Payments'),
  ];

  @override
  Widget build(BuildContext context) {
    final userId = context.select<AuthController, String?>((a) => a.current?.id);
    final ctrl = context.watch<NotificationsController>();

    if (userId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: EmptyState(
          icon: LucideIcons.bell,
          title: 'Sign in to see notifications',
          message: 'Order updates, offers and payment alerts appear here.',
          actionLabel: 'Sign in',
          onAction: () => ensureSignedIn(context),
        ),
      );
    }

    final all = ctrl.forUser(userId);
    final list = _kind == null ? all : all.where((n) => n.kind == _kind).toList();
    final unread = ctrl.unreadCount(userId);
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final today = list.where((n) => !n.at.isBefore(startOfToday)).toList();
    final earlier = list.where((n) => n.at.isBefore(startOfToday)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Mark all read',
            onPressed: unread == 0
                ? null
                : () {
                    haptic(context);
                    ctrl.markAllRead(userId);
                  },
            icon: const Icon(LucideIcons.checkCheck, size: 20),
          ),
          PopupMenuButton<String>(
            icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
            enabled: all.isNotEmpty,
            onSelected: (_) async {
              final ok = await confirm(context, title: 'Clear all notifications?', confirmLabel: 'Clear all', destructive: true);
              if (ok) ctrl.clearAll(userId);
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'clear', child: Text('Clear all'))],
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
              children: [
                for (final (kind, label) in _filters)
                  Padding(
                    padding: const EdgeInsets.only(right: Gap.sm),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _kind == kind,
                      showCheckmark: false,
                      onSelected: (_) {
                        haptic(context);
                        setState(() => _kind = kind);
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? EmptyState(
                    icon: LucideIcons.bellOff,
                    title: 'No notifications',
                    message: _kind == null ? 'You\'re all caught up. Order updates will appear here.' : 'Nothing in this category yet.',
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: Gap.xxl),
                    children: [
                      if (today.isNotEmpty) ...[
                        const _GroupLabel('Today'),
                        for (final n in today) _NoticeTile(n: n, userId: userId),
                      ],
                      if (earlier.isNotEmpty) ...[
                        const _GroupLabel('Earlier'),
                        for (final n in earlier) _NoticeTile(n: n, userId: userId),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  final String text;
  const _GroupLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xs),
        child: Text(text.toUpperCase(), style: context.text.labelSmall?.copyWith(color: context.colors.muted, letterSpacing: .8)),
      );
}

class _NoticeTile extends StatelessWidget {
  final AppNotification n;
  final String userId;
  const _NoticeTile({required this.n, required this.userId});

  IconData get _icon => switch (n.kind) {
        NoticeKind.order => LucideIcons.package,
        NoticeKind.promo => LucideIcons.tag,
        NoticeKind.payment => LucideIcons.wallet,
        NoticeKind.system => LucideIcons.info,
      };

  @override
  Widget build(BuildContext context) {
    final ctrl = context.read<NotificationsController>();
    final read = ctrl.isRead(userId, n);
    final accent = switch (n.kind) {
      NoticeKind.order => context.colors.info,
      NoticeKind.promo => context.colors.sale,
      NoticeKind.payment => context.colors.success,
      NoticeKind.system => context.colors.muted,
    };
    return Dismissible(
      key: ValueKey(n.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: context.scheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Gap.xl),
        child: const Icon(LucideIcons.trash2, color: Colors.white, size: 20),
      ),
      onDismissed: (_) {
        haptic(context);
        ctrl.dismiss(userId, n);
      },
      child: InkWell(
        onTap: () {
          ctrl.markRead(userId, n);
          if (n.orderId != null) push(context, OrderDetailScreen(orderId: n.orderId!));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: accent.withValues(alpha: .1), shape: BoxShape.circle),
                child: Icon(_icon, size: 18, color: accent),
              ),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            n.title,
                            style: context.text.bodyMedium?.copyWith(fontWeight: read ? FontWeight.w500 : FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: Gap.sm),
                        Text(ago(n.at), style: context.text.bodySmall),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(n.body, style: context.text.bodySmall?.copyWith(height: 1.35), maxLines: 3, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: Gap.sm),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: read ? Colors.transparent : context.colors.sale, shape: BoxShape.circle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
