import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/catalog_controller.dart';

/// Live HH:MM:SS countdown to the (rolling) flash sale end.
class FlashCountdown extends StatefulWidget {
  /// Boxed digits (home header) vs. plain inline text (product pill).
  final bool boxed;
  final TextStyle? style;
  const FlashCountdown({super.key, this.boxed = true, this.style});

  @override
  State<FlashCountdown> createState() => _FlashCountdownState();
}

class _FlashCountdownState extends State<FlashCountdown> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var left = context.read<CatalogController>().flashEndsAt.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    final parts = [two(left.inHours), two(left.inMinutes % 60), two(left.inSeconds % 60)];
    if (!widget.boxed) return Text(parts.join(':'), style: widget.style);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Text(':', style: context.text.titleSmall)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(color: context.scheme.primary, borderRadius: BorderRadius.circular(6)),
            child: Text(
              parts[i],
              style: TextStyle(
                color: context.scheme.onPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
