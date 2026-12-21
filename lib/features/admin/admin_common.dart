import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';

/// Renders [child] only for admins; everyone else sees an "Admins only" state.
class AdminGuard extends StatelessWidget {
  final Widget child;
  const AdminGuard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.select<AuthController, bool>((a) => a.isAdmin);
    if (isAdmin) return child;
    return EmptyState(
      icon: LucideIcons.shieldOff,
      title: 'Admins only',
      message: 'Sign in with an admin account to manage the marketplace.',
      actionLabel: 'Back to shop',
      onAction: () => Navigator.of(context).popUntil((r) => r.isFirst),
    );
  }
}

/// Admin sub-page scaffold with the guard applied.
class AdminPage extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? fab;
  final Widget? bottom;
  const AdminPage({super.key, required this.title, required this.body, this.actions, this.fab, this.bottom});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title), actions: actions),
        body: AdminGuard(child: body),
        floatingActionButton: fab,
        bottomNavigationBar: bottom,
      );
}

/// Runs an admin mutation; reports permission failures instead of crashing.
bool adminRun(BuildContext context, VoidCallback action, {String? success}) {
  try {
    action();
    if (success != null) toast(context, success);
    return true;
  } on StateError catch (e) {
    toast(context, e.message);
    return false;
  }
}

/// Small stat tile used on the dashboard and summaries.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Gap.md),
        decoration: BoxDecoration(
          border: Border.all(color: context.colors.border),
          borderRadius: BorderRadius.circular(Gap.radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Icon(icon, size: 16, color: color ?? context.colors.muted),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: Gap.sm),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: context.text.titleLarge?.copyWith(fontSize: 19)),
            ),
          ],
        ),
      );
}

/// Search field used at the top of admin lists.
class AdminSearch extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const AdminSearch({super.key, required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
        child: TextField(
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(LucideIcons.search, size: 18)),
        ),
      );
}

/// Horizontal chip row for single-choice filters.
class FilterChips<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;
  const FilterChips({super.key, required this.values, required this.selected, required this.label, required this.onSelected});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: 4),
          itemCount: values.length,
          separatorBuilder: (_, _) => const SizedBox(width: Gap.sm),
          itemBuilder: (c, i) {
            final v = values[i];
            final sel = v == selected;
            return ChoiceChip(
              label: Text(label(v)),
              selected: sel,
              showCheckmark: false,
              labelStyle: TextStyle(color: sel ? c.scheme.onPrimary : c.scheme.onSurface, fontSize: 13, fontWeight: FontWeight.w500),
              onSelected: (_) => onSelected(v),
            );
          },
        ),
      );
}

/// Section label inside forms/details.
class AdminLabel extends StatelessWidget {
  final String text;
  const AdminLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.lg, Gap.sm),
        child: Text(text.toUpperCase(), style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: .6)),
      );
}

String? requiredText(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

String? positiveInt(String? v, {bool allowZero = false}) {
  final n = int.tryParse(v?.trim() ?? '');
  if (n == null) return 'Enter a number';
  if (n < 0 || (!allowZero && n == 0)) return allowZero ? 'Must be 0 or more' : 'Must be greater than 0';
  return null;
}
