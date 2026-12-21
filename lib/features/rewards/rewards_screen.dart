import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/loyalty.dart';
import '../../state/orders_controller.dart';
import '../../widgets/auth_gate.dart';
import '../../widgets/common.dart';
import '../orders/order_detail_screen.dart';

IconData pointsKindIcon(PointsKind k) => switch (k) {
      PointsKind.earn => LucideIcons.packageCheck,
      PointsKind.redeem => LucideIcons.ticketPercent,
      PointsKind.refund => LucideIcons.rotateCcw,
      PointsKind.reversal => LucideIcons.undo2,
      PointsKind.bonus => LucideIcons.gift,
      PointsKind.adjust => LucideIcons.slidersHorizontal,
    };

String pointsKindLabel(PointsKind k) => switch (k) {
      PointsKind.earn => 'Earned',
      PointsKind.redeem => 'Redeemed',
      PointsKind.refund => 'Returned',
      PointsKind.reversal => 'Reversed',
      PointsKind.bonus => 'Bonus',
      PointsKind.adjust => 'Adjustment',
    };

class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().current;
    return Scaffold(
      appBar: AppBar(title: const Text('Simora Rewards')),
      body: user == null
          ? EmptyState(
              icon: LucideIcons.award,
              title: 'Sign in to earn points',
              message: 'Collect points on every delivered order and use them as a discount at checkout.',
              actionLabel: 'Sign in',
              onAction: () => ensureSignedIn(context),
            )
          : ListView(
              padding: const EdgeInsets.only(top: Gap.sm, bottom: Gap.xxl),
              children: [
                TierCard(user: user),
                const SizedBox(height: Gap.lg),
                const SimulatedNote('Demo loyalty programme. Points have no cash value outside this app.'),
                const SectionHeader('How it works'),
                const _HowItWorks(),
                const SectionHeader('Tiers'),
                _TierTable(current: tierFor(user.lifetimePoints)),
                SectionHeader('Points history', subtitle: '${user.pointsLog.length} entries'),
                if (user.pointsLog.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: Gap.xl),
                    child: EmptyState(
                      icon: LucideIcons.coins,
                      title: 'No points yet',
                      message: 'Points appear here once an order is delivered.',
                    ),
                  )
                else
                  PointsLedger(entries: user.pointsLog),
              ],
            ),
    );
  }
}

/// Balance, tier badge and progress to the next tier. Also used by admin.
class TierCard extends StatelessWidget {
  final AppUser user;
  final EdgeInsetsGeometry margin;
  const TierCard({super.key, required this.user, this.margin = const EdgeInsets.symmetric(horizontal: Gap.lg)});

  @override
  Widget build(BuildContext context) {
    final life = user.lifetimePoints;
    final tier = tierFor(life);
    final next = tier.next;
    return Panel(
      margin: margin,
      color: context.scheme.primary,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: context.scheme.onPrimary),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.award, size: 18, color: context.scheme.onPrimary),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Text('${tier.label} member',
                      style: context.text.titleSmall?.copyWith(color: context.scheme.onPrimary)),
                ),
                Pill('${tier.multiplier}x points', color: context.scheme.onPrimary),
              ],
            ),
            const SizedBox(height: Gap.lg),
            Text('${user.points}',
                style: context.text.headlineMedium?.copyWith(color: context.scheme.onPrimary, fontWeight: FontWeight.w700)),
            Text('points · worth ${money(user.points)}',
                style: context.text.bodySmall?.copyWith(color: context.scheme.onPrimary.withValues(alpha: .7))),
            const SizedBox(height: Gap.lg),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: LinearProgressIndicator(
                value: tierProgress(life),
                minHeight: 6,
                color: context.scheme.onPrimary,
                backgroundColor: context.scheme.onPrimary.withValues(alpha: .2),
              ),
            ),
            const SizedBox(height: Gap.sm),
            Text(
              next == null
                  ? 'Top tier reached · $life lifetime points'
                  : '${next.threshold - life} more points to ${next.label}',
              style: context.text.bodySmall?.copyWith(color: context.scheme.onPrimary.withValues(alpha: .8)),
            ),
          ],
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final rows = [
      (LucideIcons.packageCheck, 'Earn on delivery', '1 point per ৳100 paid, times your tier multiplier.'),
      (LucideIcons.ticketPercent, 'Redeem at checkout', '1 point = ৳1 off. Minimum $minRedeem points, up to ${(maxRedeemShare * 100).round()}% of the subtotal.'),
      (LucideIcons.gift, 'Welcome bonus', '$signupBonus points when you create an account.'),
      (LucideIcons.undo2, 'Refunds', 'Cancelled orders return redeemed points. Refunded orders reverse points earned.'),
    ];
    return Panel(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: Gap.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: context.colors.subtle, shape: BoxShape.circle),
                  child: Icon(rows[i].$1, size: 18),
                ),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rows[i].$2, style: context.text.titleSmall),
                      const SizedBox(height: 2),
                      Text(rows[i].$3, style: context.text.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TierTable extends StatelessWidget {
  final Tier current;
  const _TierTable({required this.current});

  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final t in Tier.values) ...[
              if (t.index > 0) const Divider(),
              Container(
                color: t == current ? context.colors.subtle : null,
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
                child: Row(
                  children: [
                    Icon(t == current ? LucideIcons.badgeCheck : LucideIcons.medal,
                        size: 18, color: t == current ? context.colors.success : context.colors.muted),
                    const SizedBox(width: Gap.md),
                    Expanded(child: Text(t.label, style: context.text.titleSmall)),
                    Flexible(
                      child: Text(
                        '${t.threshold == 0 ? 'Start' : '${t.threshold}+ pts'} · ${t.multiplier}x',
                        style: context.text.bodySmall,
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
}

/// Points history rows. Tapping an order-linked entry opens the order (when it exists).
class PointsLedger extends StatelessWidget {
  final List<PointsEntry> entries;
  final int? limit;
  const PointsLedger({super.key, required this.entries, this.limit});

  @override
  Widget build(BuildContext context) {
    final orders = context.read<OrdersController>();
    final list = limit == null ? entries : entries.take(limit!).toList();
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0) const Divider(indent: 64),
            Builder(builder: (context) {
              final e = list[i];
              final positive = e.delta > 0;
              final canOpen = e.orderId != null && orders.byId(e.orderId!) != null;
              return ListTile(
                onTap: canOpen ? () => push(context, OrderDetailScreen(orderId: e.orderId!)) : null,
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: context.colors.subtle,
                  child: Icon(pointsKindIcon(e.kind), size: 16, color: context.scheme.onSurface),
                ),
                title: Text(e.reason, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w500), maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('${pointsKindLabel(e.kind)} · ${dateTime(e.at)}', style: context.text.bodySmall),
                trailing: Text(
                  '${positive ? '+' : '−'}${e.delta.abs()}',
                  style: context.text.titleSmall?.copyWith(color: positive ? context.colors.success : context.scheme.error),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
