import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/catalog_controller.dart';
import '../../widgets/common.dart';
import 'admin_common.dart';

String couponValue(Coupon c) => switch (c.type) {
      CouponType.percent => '${c.value}% off${c.maxDiscount > 0 ? ' · max ${money(c.maxDiscount)}' : ''}',
      CouponType.flat => '${money(c.value)} off',
      CouponType.freeShipping => 'Free shipping',
    };

class AdminCouponsSection extends StatelessWidget {
  const AdminCouponsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final list = catalog.coupons;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => push(context, const CouponEditorScreen()),
        icon: const Icon(LucideIcons.plus),
        label: const Text('Coupon'),
      ),
      body: list.isEmpty
          ? const EmptyState(icon: LucideIcons.ticket, title: 'No coupons', message: 'Create a promo code customers can apply in the cart.')
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(0, Gap.md, 0, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: Gap.sm),
              itemBuilder: (_, i) {
                final c = list[i];
                return Panel(
                  onTap: () => push(context, CouponEditorScreen(coupon: c)),
                  padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.sm, Gap.md),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Text(c.code, style: context.text.titleSmall?.copyWith(letterSpacing: .8)),
                          const SizedBox(width: Gap.sm),
                          if (c.expired)
                            Pill('Expired', color: context.scheme.error)
                          else if (!c.active)
                            Pill('Inactive', color: context.colors.muted),
                        ]),
                        const SizedBox(height: 2),
                        Text(couponValue(c), style: context.text.bodyMedium),
                        Text(
                          [
                            if (c.minSpend > 0) 'Min ${money(c.minSpend)}',
                            if (c.expiresAt != null) 'Expires ${dateShort(c.expiresAt!)}',
                          ].join(' · ').ifEmpty('No minimum · No expiry'),
                          style: context.text.bodySmall,
                        ),
                      ]),
                    ),
                    Switch(
                      value: c.active,
                      onChanged: (v) {
                        c.active = v;
                        catalog.saveCoupon(c);
                      },
                    ),
                  ]),
                );
              },
            ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class CouponEditorScreen extends StatefulWidget {
  final Coupon? coupon;
  const CouponEditorScreen({super.key, this.coupon});

  @override
  State<CouponEditorScreen> createState() => _CouponEditorScreenState();
}

class _CouponEditorScreenState extends State<CouponEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final Coupon? _c = widget.coupon;
  late final _code = TextEditingController(text: _c?.code);
  late final _value = TextEditingController(text: _c == null ? '' : '${_c.value}');
  late final _min = TextEditingController(text: '${_c?.minSpend ?? 0}');
  late final _max = TextEditingController(text: '${_c?.maxDiscount ?? 0}');
  late final _desc = TextEditingController(text: _c?.description);
  late CouponType _type = _c?.type ?? CouponType.percent;
  late DateTime? _expires = _c?.expiresAt;
  late bool _active = _c?.active ?? true;

  @override
  void dispose() {
    for (final c in [_code, _value, _min, _max, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final catalog = context.read<CatalogController>();
    final c = Coupon(
      code: _code.text.trim().toUpperCase(),
      type: _type,
      value: _type == CouponType.freeShipping ? 0 : int.parse(_value.text.trim()),
      minSpend: int.parse(_min.text.trim()),
      maxDiscount: _type == CouponType.percent ? int.parse(_max.text.trim()) : 0,
      description: _desc.text.trim(),
      active: _active,
      expiresAt: _expires,
    );
    catalog.saveCoupon(c);
    toast(context, _c == null ? 'Coupon created' : 'Coupon saved');
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirm(context, title: 'Delete ${_c!.code}?', message: 'Customers will no longer be able to apply it.', confirmLabel: 'Delete', destructive: true);
    if (!ok || !mounted) return;
    context.read<CatalogController>().deleteCoupon(_c.code);
    toast(context, 'Coupon deleted');
    Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 2)),
      initialDate: _expires != null && _expires!.isAfter(now) ? _expires! : now.add(const Duration(days: 30)),
    );
    // Valid through the end of the chosen day.
    if (d != null) setState(() => _expires = DateTime(d.year, d.month, d.day, 23, 59, 59));
  }

  @override
  Widget build(BuildContext context) {
    final existing = context.read<CatalogController>().coupons.map((c) => c.code).toSet();
    const gap = SizedBox(height: Gap.md);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return AdminPage(
      title: _c == null ? 'New coupon' : 'Edit coupon',
      actions: [
        if (_c != null) IconButton(tooltip: 'Delete', onPressed: _delete, icon: Icon(LucideIcons.trash2, color: context.scheme.error)),
      ],
      bottom: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
          child: FilledButton(onPressed: _save, child: Text(_c == null ? 'Create coupon' : 'Save changes')),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(Gap.lg),
          children: [
            TextFormField(
              controller: _code,
              enabled: _c == null, // code is the key; recreate to rename
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')), LengthLimitingTextInputFormatter(16)],
              decoration: const InputDecoration(labelText: 'Code', hintText: 'e.g. EID20'),
              validator: (v) {
                final code = v?.trim().toUpperCase() ?? '';
                if (code.length < 3) return 'At least 3 letters or digits';
                if (_c == null && existing.contains(code)) return 'This code already exists';
                return null;
              },
            ),
            gap,
            DropdownButtonFormField<CouponType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const [
                DropdownMenuItem(value: CouponType.percent, child: Text('Percentage off')),
                DropdownMenuItem(value: CouponType.flat, child: Text('Flat amount off')),
                DropdownMenuItem(value: CouponType.freeShipping, child: Text('Free shipping')),
              ],
              onChanged: (v) => setState(() => _type = v!),
            ),
            if (_type != CouponType.freeShipping) ...[
              gap,
              TextFormField(
                controller: _value,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: InputDecoration(
                  labelText: _type == CouponType.percent ? 'Discount %' : 'Discount amount',
                  prefixText: _type == CouponType.flat ? '৳ ' : null,
                  suffixText: _type == CouponType.percent ? '%' : null,
                ),
                validator: (v) {
                  final e = positiveInt(v);
                  if (e != null) return e;
                  return _type == CouponType.percent && int.parse(v!.trim()) > 90 ? 'Max 90%' : null;
                },
              ),
            ],
            gap,
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextFormField(
                  controller: _min,
                  keyboardType: TextInputType.number,
                  inputFormatters: digits,
                  decoration: const InputDecoration(labelText: 'Min spend', prefixText: '৳ '),
                  validator: (v) => positiveInt(v, allowZero: true),
                ),
              ),
              if (_type == CouponType.percent) ...[
                const SizedBox(width: Gap.md),
                Expanded(
                  child: TextFormField(
                    controller: _max,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    decoration: const InputDecoration(labelText: 'Max discount', prefixText: '৳ ', helperText: '0 = no cap'),
                    validator: (v) => positiveInt(v, allowZero: true),
                  ),
                ),
              ],
            ]),
            gap,
            TextFormField(
              controller: _desc,
              decoration: const InputDecoration(labelText: 'Description', hintText: 'Shown to customers'),
              validator: requiredText,
            ),
            gap,
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.calendar, size: 20),
              title: Text(_expires == null ? 'No expiry date' : 'Expires ${dateShort(_expires!)}'),
              trailing: _expires == null
                  ? TextButton(onPressed: _pickDate, child: const Text('Set'))
                  : IconButton(tooltip: 'Remove expiry', onPressed: () => setState(() => _expires = null), icon: const Icon(LucideIcons.x, size: 18)),
              onTap: _pickDate,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
          ],
        ),
      ),
    );
  }
}
