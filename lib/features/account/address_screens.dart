import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';

class AddressListScreen extends StatelessWidget {
  const AddressListScreen({super.key, this.selectMode = false});

  /// When true, tapping an address pops it as the result.
  final bool selectMode;

  Future<void> _add(BuildContext context) async {
    final a = await push<Address>(context, const AddressFormScreen());
    if (a != null && selectMode && context.mounted) Navigator.pop(context, a);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final user = auth.current;
    final list = user?.addresses ?? const <Address>[];
    return Scaffold(
      appBar: AppBar(title: Text(selectMode ? 'Choose address' : 'My addresses')),
      body: user == null
          ? const EmptyState(icon: LucideIcons.mapPin, title: 'Not signed in', message: 'Sign in to manage your addresses.')
          : list.isEmpty
              ? EmptyState(
                  icon: LucideIcons.mapPin,
                  title: 'No saved addresses',
                  message: 'Add an address for faster checkout.',
                  actionLabel: 'Add address',
                  onAction: () => _add(context),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: Gap.lg),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: Gap.md),
                  itemBuilder: (c, i) {
                    final a = list[i];
                    return Panel(
                      onTap: selectMode ? () => Navigator.pop(context, a) : () => push(context, AddressFormScreen(initial: a)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Pill(a.label, color: context.colors.muted, icon: _labelIcon(a.label)),
                          if (a.isDefault) ...[const SizedBox(width: Gap.sm), Pill('Default', color: context.colors.success)],
                          const Spacer(),
                          if (selectMode) const Icon(LucideIcons.chevronRight, size: 18),
                        ]),
                        const SizedBox(height: Gap.sm),
                        Text(a.name, style: context.text.titleSmall),
                        Text(a.phone, style: context.text.bodySmall),
                        const SizedBox(height: 2),
                        Text(a.full),
                        if (!selectMode) ...[
                          const SizedBox(height: Gap.xs),
                          Wrap(spacing: Gap.xs, children: [
                            if (!a.isDefault)
                              TextButton(onPressed: () => auth.setDefaultAddress(a.id), child: const Text('Set as default')),
                            TextButton(onPressed: () => push(context, AddressFormScreen(initial: a)), child: const Text('Edit')),
                            TextButton(
                              style: TextButton.styleFrom(foregroundColor: context.scheme.error),
                              onPressed: () async {
                                final ok = await confirm(context,
                                    title: 'Delete address?', message: a.full, confirmLabel: 'Delete', destructive: true);
                                if (ok) auth.deleteAddress(a.id);
                              },
                              child: const Text('Delete'),
                            ),
                          ]),
                        ],
                      ]),
                    );
                  },
                ),
      bottomNavigationBar: user == null || list.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.md),
                child: OutlinedButton.icon(
                  onPressed: () => _add(context),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('Add new address'),
                ),
              ),
            ),
    );
  }
}

IconData _labelIcon(String label) => switch (label) {
      'Home' => LucideIcons.house,
      'Office' => LucideIcons.briefcase,
      _ => LucideIcons.mapPin,
    };

const _cities = [
  'Dhaka', 'Chattogram', 'Sylhet', 'Rajshahi', 'Khulna', 'Barishal', //
  'Rangpur', 'Mymensingh', 'Cumilla', 'Gazipur', 'Narayanganj', 'Cox\'s Bazar',
];

class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, this.initial});
  final Address? initial;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _phone;
  late final _line = TextEditingController(text: widget.initial?.line);
  late final _area = TextEditingController(text: widget.initial?.area);
  late String _label = widget.initial?.label ?? 'Home';
  late String? _city = widget.initial?.city ?? 'Dhaka';
  late bool _default;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().current;
    _name = TextEditingController(text: widget.initial?.name ?? user?.name);
    _phone = TextEditingController(text: widget.initial?.phone ?? user?.phone);
    _default = widget.initial?.isDefault ?? (user?.addresses.isEmpty ?? true);
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _line, _area]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final a = Address(
      id: widget.initial?.id ?? newId('a'),
      label: _label,
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      line: _line.text.trim(),
      area: _area.text.trim(),
      city: _city!,
      isDefault: _default,
    );
    context.read<AuthController>().saveAddress(a);
    haptic(context);
    Navigator.pop(context, a);
  }

  @override
  Widget build(BuildContext context) {
    final cities = [..._cities, if (_city != null && !_cities.contains(_city)) _city!];
    String? required(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.initial == null ? 'Add address' : 'Edit address')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(Gap.lg),
          children: [
            Text('Label', style: context.text.titleSmall),
            const SizedBox(height: Gap.sm),
            Wrap(spacing: Gap.sm, children: [
              for (final l in const ['Home', 'Office', 'Other'])
                ChoiceChip(
                  label: Text(l),
                  avatar: Icon(_labelIcon(l), size: 16, color: _label == l ? context.scheme.onPrimary : null),
                  showCheckmark: false,
                  selected: _label == l,
                  labelStyle: TextStyle(color: _label == l ? context.scheme.onPrimary : null),
                  onSelected: (_) => setState(() => _label = l),
                ),
            ]),
            const SizedBox(height: Gap.lg),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: required,
            ),
            const SizedBox(height: Gap.md),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
              decoration: const InputDecoration(labelText: 'Phone number', hintText: '01XXXXXXXXX'),
              validator: (v) => RegExp(r'^01[3-9]\d{8}$').hasMatch(v ?? '') ? null : 'Enter an 11-digit number starting with 01',
            ),
            const SizedBox(height: Gap.md),
            TextFormField(
              controller: _line,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'House, road, building'),
              validator: required,
            ),
            const SizedBox(height: Gap.md),
            TextFormField(
              controller: _area,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Area', hintText: 'e.g. Dhanmondi'),
              validator: required,
            ),
            const SizedBox(height: Gap.md),
            DropdownButtonFormField<String>(
              initialValue: _city,
              decoration: const InputDecoration(labelText: 'City'),
              items: [for (final c in cities) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => setState(() => _city = v),
              validator: (v) => v == null ? 'Required' : null,
            ),
            const SizedBox(height: Gap.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _default,
              onChanged: (v) => setState(() => _default = v),
              title: const Text('Set as default address'),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.md),
          child: FilledButton(onPressed: _save, child: const Text('Save address')),
        ),
      ),
    );
  }
}
