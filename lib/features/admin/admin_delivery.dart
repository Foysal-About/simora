import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';
import 'admin_common.dart';

/// Automatic steps and what each one leads to.
const _steps = <(OrderStatus, String)>[
  (OrderStatus.placed, 'Placed → Confirmed'),
  (OrderStatus.confirmed, 'Confirmed → Processing'),
  (OrderStatus.processing, 'Processing → Packed'),
  (OrderStatus.packed, 'Packed → Shipped'),
  (OrderStatus.shipped, 'Shipped → In Transit'),
  (OrderStatus.inTransit, 'In Transit → Out for Delivery'),
  (OrderStatus.outForDelivery, 'Out for Delivery → Delivered / Failed'),
  (OrderStatus.deliveryFailed, 'Failed → Re-attempt / Return to seller'),
  (OrderStatus.returnRequested, 'Return Requested → Returned'),
  (OrderStatus.returned, 'Returned → Refunded'),
];

class AdminDeliverySection extends StatefulWidget {
  const AdminDeliverySection({super.key});

  @override
  State<AdminDeliverySection> createState() => _AdminDeliverySectionState();
}

class _AdminDeliverySectionState extends State<AdminDeliverySection> {
  late Map<OrderStatus, int> _intervals;
  late int _fail;
  late int _returnDays;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final c = context.read<OrdersController>().config;
    _intervals = {...c.intervals};
    _fail = c.failChance;
    _returnDays = c.returnWindowDays;
    _dirty = false;
  }

  void _preset(String name) {
    setState(() {
      _intervals = {..._intervals, ...DeliveryConfig.preset(name)};
      _dirty = true;
    });
  }

  Future<void> _edit(OrderStatus s, String label) async {
    final secs = _intervals[s] ?? 60;
    final unit = secs % 3600 == 0 && secs >= 3600 ? 3600 : (secs % 60 == 0 && secs >= 60 ? 60 : 1);
    final r = await showDialog<int>(context: context, builder: (_) => _IntervalDialog(label: label, seconds: secs, unit: unit));
    if (r == null) return;
    setState(() {
      _intervals[s] = r;
      _dirty = true;
    });
  }

  void _save() {
    if (adminRun(
      context,
      () => context.read<OrdersController>().updateConfig(intervals: _intervals, failChance: _fail, returnWindowDays: _returnDays),
      success: 'Delivery settings saved',
    )) {
      setState(() => _dirty = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctl = context.watch<OrdersController>();
    final paused = ctl.config.paused;
    final active = ctl.orders.where((o) => o.status.isActive || o.status == OrderStatus.returnRequested).length;
    final journey = _steps.take(7).fold(0, (s, e) => s + (_intervals[e.$1] ?? 0));
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          const SizedBox(height: Gap.md),
          Panel(
            color: paused ? context.colors.warning.withValues(alpha: .08) : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(paused ? LucideIcons.pause : LucideIcons.play, size: 20, color: paused ? context.colors.warning : context.colors.success),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Text(paused ? 'Automation paused' : 'Automation running',
                      style: context.text.titleMedium?.copyWith(color: paused ? context.colors.warning : context.colors.success)),
                ),
                Switch(
                  value: !paused,
                  onChanged: (v) => adminRun(context, () => ctl.setGlobalPaused(!v), success: v ? 'Automation resumed' : 'Automation paused'),
                ),
              ]),
              const SizedBox(height: Gap.sm),
              Text(
                paused
                    ? 'Orders stay at their current status. Time spent paused is not counted when you resume.'
                    : '$active orders in progress. Orders advance automatically, even while the app is closed.',
                style: context.text.bodySmall,
              ),
              const SizedBox(height: Gap.md),
              OutlinedButton.icon(
                onPressed: () {
                  ctl.tick();
                  toast(context, 'Processed all due delivery steps');
                },
                icon: const Icon(LucideIcons.refreshCw, size: 18),
                label: const Text('Run due steps now'),
              ),
            ]),
          ),
          const AdminLabel('Presets'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            child: Row(children: [
              for (final (key, label) in [('fast', 'Fast · 10s'), ('demo', 'Demo · ~12m'), ('realistic', 'Realistic · days')]) ...[
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 4)),
                    onPressed: () => _preset(key),
                    child: FittedBox(child: Text(label)),
                  ),
                ),
                if (key != 'realistic') const SizedBox(width: Gap.sm),
              ],
            ]),
          ),
          AdminLabel('Step intervals · full journey ${durationLabel(Duration(seconds: journey))}'),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: Gap.xs),
            child: Column(children: [
              for (final (s, label) in _steps)
                ListTile(
                  dense: true,
                  leading: Icon(statusIcon(s), size: 18, color: statusColor(context, s)),
                  title: Text(label, style: context.text.bodyMedium),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(durationLabel(Duration(seconds: _intervals[s] ?? 60)), style: context.text.titleSmall),
                    const SizedBox(width: 4),
                    Icon(LucideIcons.pencil, size: 14, color: context.colors.muted),
                  ]),
                  onTap: () => _edit(s, label),
                ),
            ]),
          ),
          AdminLabel('Delivery failure chance · $_fail%'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
            child: Slider(
              value: _fail.toDouble(),
              max: 100,
              divisions: 20,
              label: '$_fail%',
              onChanged: (v) => setState(() {
                _fail = v.round();
                _dirty = true;
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            child: Text('Chance that an out-for-delivery attempt fails. Two failures return the order to the seller.', style: context.text.bodySmall),
          ),
          const AdminLabel('Return window'),
          Panel(
            child: Row(children: [
              const Expanded(child: Text('Days after delivery a customer can request a return')),
              QtyStepper(
                value: _returnDays,
                min: 0,
                max: 60,
                onChanged: (v) => setState(() {
                  _returnDays = v;
                  _dirty = true;
                }),
              ),
            ]),
          ),
          const SizedBox(height: Gap.lg),
          const SimulatedNote('All delivery events are simulated on this device. No real couriers are contacted.'),
        ],
      ),
      bottomNavigationBar: _dirty
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => setState(_load), child: const Text('Discard')),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(child: FilledButton(onPressed: _save, child: const Text('Save changes'))),
                ]),
              ),
            )
          : null,
    );
  }
}

class _IntervalDialog extends StatefulWidget {
  final String label;
  final int seconds;
  final int unit;
  const _IntervalDialog({required this.label, required this.seconds, required this.unit});

  @override
  State<_IntervalDialog> createState() => _IntervalDialogState();
}

class _IntervalDialogState extends State<_IntervalDialog> {
  late final _ctl = TextEditingController(text: '${widget.seconds ~/ widget.unit}');
  late int _unit = widget.unit;
  String? _error;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _submit() {
    final n = int.tryParse(_ctl.text.trim());
    final secs = (n ?? 0) * _unit;
    if (n == null || n <= 0) return setState(() => _error = 'Enter a whole number above 0');
    if (secs < 5) return setState(() => _error = 'Minimum is 5 seconds');
    if (secs > 30 * 86400) return setState(() => _error = 'Maximum is 30 days');
    Navigator.pop(context, secs);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.label, style: context.text.titleMedium),
        content: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _ctl,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(errorText: _error, errorMaxLines: 2),
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(width: Gap.sm),
          DropdownButton<int>(
            value: _unit,
            underline: const SizedBox(),
            items: const [
              DropdownMenuItem(value: 1, child: Text('sec')),
              DropdownMenuItem(value: 60, child: Text('min')),
              DropdownMenuItem(value: 3600, child: Text('hours')),
            ],
            onChanged: (v) => setState(() => _unit = v!),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _submit, child: const Text('Set')),
        ],
      );
}
