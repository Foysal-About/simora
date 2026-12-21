import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/settings_controller.dart';

// ---------------------------------------------------------------- navigation & feedback

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Light haptic tick, respecting the user's setting.
void haptic(BuildContext context, {bool strong = false}) {
  if (!context.read<SettingsController>().haptics) return;
  strong ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
}

void toast(BuildContext context, String message, {String? actionLabel, VoidCallback? onAction}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(message),
    duration: const Duration(seconds: 2),
    action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
  ));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          style: destructive ? TextButton.styleFrom(foregroundColor: c.scheme.error) : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Standard scrollable bottom sheet.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool scrollable = true}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: scrollable,
      useSafeArea: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: builder(c),
      ),
    );

/// Picks one reason from a list; used for cancel/return flows.
Future<String?> pickReason(BuildContext context, String title, List<String> reasons) => showAppSheet<String>(
      context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
              child: Text(title, style: c.text.titleMedium),
            ),
            for (final r in reasons)
              ListTile(title: Text(r), trailing: const Icon(LucideIcons.chevronRight, size: 18), onTap: () => Navigator.pop(c, r)),
            const SizedBox(height: Gap.sm),
          ],
        ),
      ),
    );

// ---------------------------------------------------------------- glass

/// Frosted-glass surface: blurs whatever scrolls behind it.
/// Use for floating chrome (nav bar, sticky action bars), not for list content:
/// each instance is a backdrop blur, which is costly inside scrolling grids.
class Glass extends StatelessWidget {
  final Widget child;
  final bool topBorder;
  const Glass({super.key, required this.child, this.topBorder = true});

  @override
  Widget build(BuildContext context) => ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.scheme.surface.withValues(alpha: .72),
              border: topBorder ? Border(top: BorderSide(color: context.colors.border.withValues(alpha: .7))) : null,
            ),
            child: child,
          ),
        ),
      );
}

// ---------------------------------------------------------------- images

class AppImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double radius;
  final double? width, height;

  const AppImage(this.url, {super.key, this.fit = BoxFit.cover, this.radius = 0, this.width, this.height});

  @override
  Widget build(BuildContext context) {
    final bg = context.colors.subtle;
    Widget img = url.isEmpty
        ? Container(color: bg, child: Icon(LucideIcons.image, color: context.colors.muted))
        : CachedNetworkImage(
            imageUrl: url,
            fit: fit,
            width: width,
            height: height,
            fadeInDuration: const Duration(milliseconds: 180),
            placeholder: (_, _) => Container(color: bg),
            errorWidget: (_, _, _) => Container(
              color: bg,
              alignment: Alignment.center,
              child: Icon(LucideIcons.imageOff, color: context.colors.muted, size: 20),
            ),
          );
    img = ColoredBox(color: bg, child: img);
    if (radius > 0) img = ClipRRect(borderRadius: BorderRadius.circular(radius), child: img);
    return SizedBox(width: width, height: height, child: img);
  }
}

// ---------------------------------------------------------------- price & rating

class PriceTag extends StatelessWidget {
  final int price;
  final int? mrp;
  final double size;
  final bool showPercent;

  const PriceTag({super.key, required this.price, this.mrp, this.size = 15, this.showPercent = false});

  @override
  Widget build(BuildContext context) {
    final hasDiscount = mrp != null && mrp! > price;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(money(price), style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: context.scheme.onSurface)),
        if (hasDiscount)
          Text(
            money(mrp!),
            style: TextStyle(fontSize: size * .78, color: context.colors.muted, decoration: TextDecoration.lineThrough),
          ),
        if (hasDiscount && showPercent)
          Text(
            '-${((mrp! - price) * 100 / mrp!).round()}%',
            style: TextStyle(fontSize: size * .78, color: context.colors.sale, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }
}

class RatingInline extends StatelessWidget {
  final double rating;
  final int? count;
  final double size;

  const RatingInline({super.key, required this.rating, this.count, this.size = 12});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: size + 3, color: context.colors.star),
          const SizedBox(width: 2),
          Text(rating.toStringAsFixed(1), style: TextStyle(fontSize: size, fontWeight: FontWeight.w600)),
          if (count != null) Text(' ($count)', style: TextStyle(fontSize: size, color: context.colors.muted)),
        ],
      );
}

class StarRow extends StatelessWidget {
  final double rating;
  final double size;
  const StarRow({super.key, required this.rating, this.size = 16});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            Icon(
              rating >= i ? Icons.star_rounded : (rating >= i - .5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
              size: size,
              color: context.colors.star,
            ),
        ],
      );
}

// ---------------------------------------------------------------- layout helpers

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  const SectionHeader(this.title, {super.key, this.subtitle, this.actionLabel, this.onAction, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.sm, Gap.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleMedium?.copyWith(fontSize: 17)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: context.text.bodySmall),
                  ],
                ],
              ),
            ),
            ?trailing,
            if (actionLabel != null)
              TextButton(
                onPressed: onAction,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(actionLabel!),
                  const Icon(LucideIcons.chevronRight, size: 16),
                ]),
              ),
          ],
        ),
      );
}

/// Bordered surface used for grouped content.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color? color;

  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Gap.lg),
    this.margin = const EdgeInsets.symmetric(horizontal: Gap.lg),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Material(
          color: color ?? context.scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Gap.radius),
            side: BorderSide(color: context.colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: context.colors.subtle, shape: BoxShape.circle),
                child: Icon(icon, size: 30, color: context.colors.muted),
              ),
              const SizedBox(height: Gap.lg),
              Text(title, style: context.text.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: Gap.sm),
              Text(message, style: context.text.bodyMedium?.copyWith(color: context.colors.muted), textAlign: TextAlign.center),
              if (actionLabel != null) ...[
                const SizedBox(height: Gap.xl),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      );
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: LucideIcons.circleAlert,
        title: 'Something went wrong',
        message: message,
        actionLabel: 'Try again',
        onAction: onRetry,
      );
}

/// Small pill label, e.g. "-20%", "Simulated".
class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final Color? textColor;
  final bool solid;
  final IconData? icon;

  const Pill(this.text, {super.key, required this.color, this.textColor, this.solid = false, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: solid ? color : color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 12, color: solid ? (textColor ?? Colors.white) : color), const SizedBox(width: 4)],
            Text(
              text,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: solid ? (textColor ?? Colors.white) : color, height: 1.2),
            ),
          ],
        ),
      );
}

/// Inline notice that marks simulated data (payments, delivery, couriers).
class SimulatedNote extends StatelessWidget {
  final String text;
  final EdgeInsetsGeometry margin;
  const SimulatedNote(this.text, {super.key, this.margin = const EdgeInsets.symmetric(horizontal: Gap.lg)});

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Container(
          padding: const EdgeInsets.all(Gap.md),
          decoration: BoxDecoration(
            color: context.colors.info.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(Gap.radiusSm),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.flaskConical, size: 16, color: context.colors.info),
              const SizedBox(width: Gap.sm),
              Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: context.colors.info, height: 1.35))),
            ],
          ),
        ),
      );
}

class QtyStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  const QtyStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 20});

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, bool enabled, int next) => InkResponse(
          onTap: enabled
              ? () {
                  haptic(context);
                  onChanged(next);
                }
              : null,
          radius: 18,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(i, size: 16, color: enabled ? context.scheme.onSurface : context.colors.border),
          ),
        );
    return Container(
      decoration: BoxDecoration(border: Border.all(color: context.colors.border), borderRadius: BorderRadius.circular(100)),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(LucideIcons.minus, value > min, value - 1),
          SizedBox(width: 26, child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600))),
          btn(LucideIcons.plus, value < max, value + 1),
        ],
      ),
    );
  }
}

/// Key/value row used in summaries and specs.
class KV extends StatelessWidget {
  final String k;
  final String v;
  final bool bold;
  final Color? valueColor;
  const KV(this.k, this.v, {super.key, this.bold = false, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final style = bold ? context.text.titleSmall : context.text.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(k, style: bold ? style : style?.copyWith(color: context.colors.muted))),
          const SizedBox(width: Gap.md),
          Flexible(child: Text(v, textAlign: TextAlign.right, style: style?.copyWith(color: valueColor))),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- order status visuals

Color statusColor(BuildContext context, OrderStatus s) {
  final c = context.colors;
  return switch (s) {
    OrderStatus.delivered => c.success,
    OrderStatus.cancelled || OrderStatus.deliveryFailed => context.scheme.error,
    OrderStatus.returnRequested || OrderStatus.returned || OrderStatus.refunded => c.warning,
    OrderStatus.placed || OrderStatus.confirmed => c.muted,
    _ => c.info,
  };
}

IconData statusIcon(OrderStatus s) => switch (s) {
      OrderStatus.placed => LucideIcons.receipt,
      OrderStatus.confirmed => LucideIcons.circleCheck,
      OrderStatus.processing => LucideIcons.settings2,
      OrderStatus.packed => LucideIcons.package,
      OrderStatus.shipped => LucideIcons.truck,
      OrderStatus.inTransit => LucideIcons.route,
      OrderStatus.outForDelivery => LucideIcons.bike,
      OrderStatus.delivered => LucideIcons.packageCheck,
      OrderStatus.deliveryFailed => LucideIcons.circleAlert,
      OrderStatus.cancelled => LucideIcons.circleX,
      OrderStatus.returnRequested => LucideIcons.undo2,
      OrderStatus.returned => LucideIcons.packageOpen,
      OrderStatus.refunded => LucideIcons.wallet,
    };

class StatusChip extends StatelessWidget {
  final OrderStatus status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) => Pill(status.label, color: statusColor(context, status));
}

IconData paymentIcon(PaymentMethod m) => switch (m) {
      PaymentMethod.cod => LucideIcons.banknote,
      PaymentMethod.card => LucideIcons.creditCard,
      PaymentMethod.bkash || PaymentMethod.nagad => LucideIcons.smartphone,
    };

/// Brand color for wallet logos (approximate; marks are drawn as text, not trademarks).
Color walletColor(PaymentMethod m) => switch (m) {
      PaymentMethod.bkash => const Color(0xFFE2136E),
      PaymentMethod.nagad => const Color(0xFFEC1C24),
      _ => const Color(0xFF18181B),
    };

IconData categoryIcon(String key) => switch (key) {
      'smartphone' => LucideIcons.smartphone,
      'laptop' => LucideIcons.laptop,
      'headphones' => LucideIcons.headphones,
      'shirt' => LucideIcons.shirt,
      'shoppingBag' => LucideIcons.shoppingBag,
      'watch' => LucideIcons.watch,
      'gem' => LucideIcons.gem,
      'sparkles' => LucideIcons.sparkles,
      'sofa' => LucideIcons.sofa,
      'chefHat' => LucideIcons.chefHat,
      'apple' => LucideIcons.apple,
      'dumbbell' => LucideIcons.dumbbell,
      'gift' => LucideIcons.gift,
      'book' => LucideIcons.book,
      'baby' => LucideIcons.baby,
      'car' => LucideIcons.car,
      _ => LucideIcons.tag,
    };

const categoryIconKeys = [
  'smartphone', 'laptop', 'headphones', 'shirt', 'shoppingBag', 'watch', 'gem', 'sparkles', //
  'sofa', 'chefHat', 'apple', 'dumbbell', 'gift', 'book', 'baby', 'car', 'tag',
];
