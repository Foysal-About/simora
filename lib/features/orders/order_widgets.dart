import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';

/// Rebuilds [builder] every second (for live countdowns).
class SecondTicker extends StatefulWidget {
  final WidgetBuilder builder;
  const SecondTicker({super.key, required this.builder});

  @override
  State<SecondTicker> createState() => _SecondTickerState();
}

class _SecondTickerState extends State<SecondTicker> {
  late final Timer _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// "Next update in 01:23", or a paused/updating label. Null when nothing is scheduled.
String? nextUpdateLabel(OrdersController orders, Order o) {
  if (o.status.isFinal || o.status == OrderStatus.delivered) return null;
  if (orders.config.paused || o.paused) return 'Delivery updates paused by admin';
  final next = orders.nextStepAt(o);
  if (next == null) return null;
  final left = next.difference(DateTime.now());
  if (left.isNegative) return 'Updating…';
  final h = left.inHours;
  final m = (left.inMinutes % 60).toString().padLeft(2, '0');
  final s = (left.inSeconds % 60).toString().padLeft(2, '0');
  return 'Next update in ${h > 0 ? '$h:' : ''}$m:$s';
}

/// 0..1 progress along the happy-path journey.
double journeyProgress(Order o) {
  final s = o.status == OrderStatus.deliveryFailed ? OrderStatus.outForDelivery : o.status;
  final i = OrderStatus.journey.indexOf(s);
  return i < 0 ? 1 : i / (OrderStatus.journey.length - 1);
}

/// Tappable label/value row that copies the value.
class CopyRow extends StatelessWidget {
  final String label, value;
  const CopyRow({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () {
          Clipboard.setData(ClipboardData(text: value));
          haptic(context);
          toast(context, '$label copied');
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(label, style: context.text.bodyMedium?.copyWith(color: context.colors.muted))),
            Flexible(child: Text(value, style: context.text.titleSmall, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 6),
            Icon(LucideIcons.copy, size: 14, color: context.colors.muted),
          ]),
        ),
      );
}
