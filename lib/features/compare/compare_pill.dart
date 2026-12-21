import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/common.dart';
import 'compare_screen.dart';

/// Wraps a screen body with a floating "Compare (n)" pill shown while the
/// compare list is non-empty. Sits above the bottom inset (nav bar / home bar).
class CompareOverlay extends StatelessWidget {
  final Widget child;
  const CompareOverlay({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final n = context.select<ShoppingController, int>((s) => s.compare.length);
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.paddingOf(context).bottom + Gap.md,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
              child: n == 0
                  ? const SizedBox.shrink()
                  : Material(
                      key: const ValueKey('pill'),
                      color: context.scheme.primary,
                      elevation: 4,
                      shadowColor: Colors.black26,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          haptic(context);
                          push(context, const CompareScreen());
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.gitCompareArrows, size: 16, color: context.scheme.onPrimary),
                              const SizedBox(width: Gap.sm),
                              Text(
                                'Compare ($n)',
                                style: TextStyle(color: context.scheme.onPrimary, fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
