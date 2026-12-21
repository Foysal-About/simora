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

class AdminProductsSection extends StatefulWidget {
  const AdminProductsSection({super.key});

  @override
  State<AdminProductsSection> createState() => _AdminProductsSectionState();
}

class _AdminProductsSectionState extends State<AdminProductsSection> {
  String _q = '';
  String _cat = 'all'; // 'all', 'low', or a category id

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final q = _q.trim().toLowerCase();
    final list = catalog.allProducts.where((p) {
      if (_cat == 'low' && p.stock >= 5) return false;
      if (_cat != 'all' && _cat != 'low' && p.categoryId != _cat) return false;
      return q.isEmpty || p.title.toLowerCase().contains(q) || p.brand.toLowerCase().contains(q) || p.id.toLowerCase() == q;
    }).toList();
    final lowCount = catalog.allProducts.where((p) => p.stock < 5).length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => push(context, const ProductEditorScreen()),
        icon: const Icon(LucideIcons.plus),
        label: const Text('Product'),
      ),
      body: Column(children: [
        AdminSearch(hint: 'Search title or brand', onChanged: (v) => setState(() => _q = v)),
        FilterChips<String>(
          values: ['all', 'low', ...catalog.categories.map((c) => c.id)],
          selected: _cat,
          label: (v) => switch (v) {
            'all' => 'All (${catalog.allProducts.length})',
            'low' => 'Low stock ($lowCount)',
            _ => catalog.categoryById(v)?.name ?? v,
          },
          onSelected: (v) => setState(() => _cat = v),
        ),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(icon: LucideIcons.boxes, title: 'No products', message: 'Nothing matches this search or filter.')
              : ListView.separated(
                  padding: const EdgeInsets.only(top: Gap.sm, bottom: 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(indent: Gap.lg, endIndent: Gap.lg),
                  itemBuilder: (_, i) => _ProductRow(list[i]),
                ),
        ),
      ]),
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product p;
  const _ProductRow(this.p);

  Future<void> _setStock(BuildContext context) async {
    final ctl = TextEditingController(text: '${p.stock}');
    final v = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Set stock'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(hintText: 'Units in stock'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, int.tryParse(ctl.text)), child: const Text('Save')),
        ],
      ),
    );
    if (v != null && context.mounted) context.read<CatalogController>().setStock(p.id, v);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.read<CatalogController>();
    final low = p.stock < 5;
    return InkWell(
      onTap: () => push(context, ProductEditorScreen(product: p)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.sm, Gap.sm),
        child: Row(children: [
          Opacity(opacity: p.active ? 1 : .45, child: AppImage(p.thumbnail, width: 56, height: 56, radius: Gap.radiusSm)),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
              const SizedBox(height: 2),
              Text('${money(p.finalPrice)} · ${catalog.categoryById(p.categoryId)?.name ?? 'Uncategorized'}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
              const SizedBox(height: 4),
              Row(children: [
                InkWell(
                  onTap: () => _setStock(context),
                  child: Pill(p.stock == 0 ? 'Out of stock' : '${p.stock} in stock', color: low ? context.scheme.error : context.colors.success),
                ),
                if (p.flashPercent > 0) ...[const SizedBox(width: 4), Pill('Flash ${p.flashPercent}%', color: context.colors.sale)],
                if (!p.active) ...[const SizedBox(width: 4), Pill('Hidden', color: context.colors.muted)],
              ]),
            ]),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Decrease stock',
                onPressed: p.stock > 0 ? () => catalog.setStock(p.id, p.stock - 1) : null,
                icon: const Icon(LucideIcons.minus, size: 16),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Increase stock',
                onPressed: () => catalog.setStock(p.id, p.stock + 1),
                icon: const Icon(LucideIcons.plus, size: 16),
              ),
            ]),
            SizedBox(
              height: 28,
              child: FittedBox(
                child: Switch(
                  value: p.active,
                  onChanged: (v) {
                    p.active = v;
                    catalog.saveProduct(p);
                    toast(context, v ? 'Product published' : 'Product hidden from shop');
                  },
                ),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class ProductEditorScreen extends StatefulWidget {
  final Product? product;
  const ProductEditorScreen({super.key, this.product});

  @override
  State<ProductEditorScreen> createState() => _ProductEditorScreenState();
}

class _ProductEditorScreenState extends State<ProductEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final Product? _p = widget.product;
  late final _title = TextEditingController(text: _p?.title);
  late final _brand = TextEditingController(text: _p?.brand);
  late final _price = TextEditingController(text: _p == null ? '' : '${_p.price}');
  late final _mrp = TextEditingController(text: _p == null ? '' : '${_p.mrp}');
  late final _stock = TextEditingController(text: _p == null ? '10' : '${_p.stock}');
  late final _desc = TextEditingController(text: _p?.description);
  late final _thumb = TextEditingController(text: _p?.thumbnail);
  late final _images = TextEditingController(text: _p?.images.where((u) => u != _p.thumbnail).join('\n'));
  late String? _category = _p?.categoryId;
  late bool _featured = _p?.featured ?? false;
  late bool _active = _p?.active ?? true;
  late double _flash = (_p?.flashPercent ?? 0).toDouble();

  @override
  void dispose() {
    for (final c in [_title, _brand, _price, _mrp, _stock, _desc, _thumb, _images]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final catalog = context.read<CatalogController>();
    final thumb = _thumb.text.trim();
    final extra = _images.text.split(RegExp(r'[\n,]')).map((s) => s.trim()).where((s) => s.isNotEmpty && s != thumb);
    final p = _p ??
        Product(
          id: catalog.newProductId(),
          title: '',
          description: '',
          categoryId: _category!,
          brand: '',
          price: 0,
          mrp: 0,
          rating: 0,
          stock: 0,
          tags: [],
          thumbnail: '',
          images: [],
          variants: [],
          specs: {},
          reviews: [],
          sold: 0,
          createdAt: DateTime.now(),
        );
    p
      ..title = _title.text.trim()
      ..brand = _brand.text.trim()
      ..categoryId = _category!
      ..price = int.parse(_price.text.trim())
      ..mrp = int.parse(_mrp.text.trim())
      ..stock = int.parse(_stock.text.trim())
      ..description = _desc.text.trim()
      ..thumbnail = thumb
      ..images = [thumb, ...extra]
      ..featured = _featured
      ..active = _active
      ..flashPercent = _flash.round()
      ..specs = {...p.specs, 'Brand': _brand.text.trim()};
    catalog.saveProduct(p);
    toast(context, _p == null ? 'Product created' : 'Product saved');
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirm(context,
        title: 'Delete product?',
        message: '"${_p!.title}" will be removed from the catalog, carts and wishlists. Past orders keep their copy.',
        confirmLabel: 'Delete',
        destructive: true);
    if (!ok || !mounted) return;
    context.read<CatalogController>().deleteProduct(_p.id);
    toast(context, 'Product deleted');
    Navigator.pop(context);
  }

  InputDecoration _dec(String label, {String? hint, String? prefix}) =>
      InputDecoration(labelText: label, hintText: hint, prefixText: prefix);

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final thumb = _thumb.text.trim();
    const gap = SizedBox(height: Gap.md);
    return AdminPage(
      title: _p == null ? 'New product' : 'Edit product',
      actions: [
        if (_p != null) IconButton(tooltip: 'Delete', onPressed: _delete, icon: Icon(LucideIcons.trash2, color: context.scheme.error)),
      ],
      bottom: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
          child: FilledButton(onPressed: _save, child: Text(_p == null ? 'Create product' : 'Save changes')),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(Gap.lg),
          children: [
            Center(child: AppImage(thumb, width: 120, height: 120, radius: Gap.radius)),
            gap,
            TextFormField(controller: _title, decoration: _dec('Title'), validator: requiredText, textCapitalization: TextCapitalization.words),
            gap,
            TextFormField(controller: _brand, decoration: _dec('Brand'), validator: requiredText),
            gap,
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: _dec('Category'),
              items: [for (final c in catalog.categories) DropdownMenuItem(value: c.id, child: Text(c.name))],
              onChanged: (v) => setState(() => _category = v),
              validator: (v) => v == null ? 'Choose a category' : null,
            ),
            gap,
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextFormField(
                  controller: _price,
                  decoration: _dec('Price', prefix: '৳ '),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: positiveInt,
                ),
              ),
              const SizedBox(width: Gap.md),
              Expanded(
                child: TextFormField(
                  controller: _mrp,
                  decoration: _dec('MRP', prefix: '৳ '),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    final e = positiveInt(v);
                    if (e != null) return e;
                    final price = int.tryParse(_price.text.trim()) ?? 0;
                    return int.parse(v!.trim()) < price ? 'Must be ≥ price' : null;
                  },
                ),
              ),
            ]),
            gap,
            TextFormField(
              controller: _stock,
              decoration: _dec('Stock'),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) => positiveInt(v, allowZero: true),
            ),
            gap,
            TextFormField(controller: _desc, decoration: _dec('Description'), minLines: 3, maxLines: 6, validator: requiredText),
            gap,
            TextFormField(
              controller: _thumb,
              decoration: _dec('Thumbnail image URL', hint: 'https://…'),
              keyboardType: TextInputType.url,
              onChanged: (_) => setState(() {}),
              validator: (v) {
                final u = Uri.tryParse(v?.trim() ?? '');
                return u == null || !u.hasScheme || !u.scheme.startsWith('http') ? 'Enter a valid http(s) URL' : null;
              },
            ),
            gap,
            TextFormField(
              controller: _images,
              decoration: _dec('More image URLs', hint: 'One per line'),
              minLines: 2,
              maxLines: 5,
              keyboardType: TextInputType.url,
              onChanged: (_) => setState(() {}),
            ),
            if (_images.text.trim().isNotEmpty) ...[
              const SizedBox(height: Gap.sm),
              SizedBox(
                height: 64,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final u in _images.text.split(RegExp(r'[\n,]')).map((s) => s.trim()).where((s) => s.isNotEmpty))
                    Padding(padding: const EdgeInsets.only(right: Gap.sm), child: AppImage(u, width: 64, height: 64, radius: Gap.radiusSm)),
                ]),
              ),
            ],
            const SizedBox(height: Gap.lg),
            Text('Flash sale discount · ${_flash.round()}%', style: context.text.titleSmall),
            Slider(value: _flash, max: 50, divisions: 10, label: '${_flash.round()}%', onChanged: (v) => setState(() => _flash = v)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Featured on home'),
              value: _featured,
              onChanged: (v) => setState(() => _featured = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Published'),
              subtitle: const Text('Hidden products are not visible to customers'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
          ],
        ),
      ),
    );
  }
}
