import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/catalog_controller.dart';
import '../../widgets/common.dart';
import 'admin_common.dart';

class AdminCategoriesSection extends StatelessWidget {
  const AdminCategoriesSection({super.key});

  Future<void> _edit(BuildContext context, [ProductCategory? c]) async {
    final r = await showAppSheet<ProductCategory>(context, builder: (_) => _CategoryForm(initial: c));
    if (r == null || !context.mounted) return;
    context.read<CatalogController>().saveCategory(r);
    toast(context, c == null ? 'Category added' : 'Category saved');
  }

  Future<void> _delete(BuildContext context, ProductCategory c, int count) async {
    if (count > 0) {
      toast(context, '${c.name} still has $count products. Move or delete them first.');
      return;
    }
    final ok = await confirm(context, title: 'Delete ${c.name}?', confirmLabel: 'Delete', destructive: true);
    if (!ok || !context.mounted) return;
    final done = context.read<CatalogController>().deleteCategory(c.id);
    toast(context, done ? 'Category deleted' : 'Category is still in use');
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final counts = <String, int>{};
    for (final p in catalog.allProducts) {
      counts[p.categoryId] = (counts[p.categoryId] ?? 0) + 1;
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(LucideIcons.plus),
        label: const Text('Category'),
      ),
      body: catalog.categories.isEmpty
          ? const EmptyState(icon: LucideIcons.folderTree, title: 'No categories', message: 'Add a category to organise products.')
          : ListView.separated(
              padding: const EdgeInsets.only(top: Gap.sm, bottom: 96),
              itemCount: catalog.categories.length,
              separatorBuilder: (_, _) => const Divider(indent: Gap.lg, endIndent: Gap.lg),
              itemBuilder: (_, i) {
                final c = catalog.categories[i];
                final n = counts[c.id] ?? 0;
                return ListTile(
                  leading: CircleAvatar(backgroundColor: context.colors.subtle, child: Icon(categoryIcon(c.icon), size: 18, color: context.scheme.onSurface)),
                  title: Text(c.name),
                  subtitle: Text('$n products'),
                  onTap: () => _edit(context, c),
                  trailing: IconButton(
                    tooltip: 'Delete',
                    onPressed: () => _delete(context, c, n),
                    icon: Icon(LucideIcons.trash2, size: 18, color: n > 0 ? context.colors.muted : context.scheme.error),
                  ),
                );
              },
            ),
    );
  }
}

class _CategoryForm extends StatefulWidget {
  final ProductCategory? initial;
  const _CategoryForm({this.initial});

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  late final _name = TextEditingController(text: widget.initial?.name);
  late String _icon = widget.initial?.icon ?? 'tag';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdminGuard(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.initial == null ? 'New category' : 'Edit category', style: context.text.titleMedium),
              const SizedBox(height: Gap.lg),
              TextField(
                controller: _name,
                autofocus: widget.initial == null,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: 'Name', errorText: _error),
              ),
              const SizedBox(height: Gap.lg),
              Text('Icon', style: context.text.titleSmall),
              const SizedBox(height: Gap.sm),
              Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
                for (final k in categoryIconKeys)
                  InkWell(
                    borderRadius: BorderRadius.circular(Gap.radiusSm),
                    onTap: () => setState(() => _icon = k),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: k == _icon ? context.scheme.primary : context.colors.subtle,
                        borderRadius: BorderRadius.circular(Gap.radiusSm),
                      ),
                      child: Icon(categoryIcon(k), size: 20, color: k == _icon ? context.scheme.onPrimary : context.scheme.onSurface),
                    ),
                  ),
              ]),
              const SizedBox(height: Gap.xl),
              FilledButton(
                onPressed: () {
                  final name = _name.text.trim();
                  if (name.isEmpty) return setState(() => _error = 'Enter a name');
                  Navigator.pop(context, ProductCategory(id: widget.initial?.id ?? newId('c'), name: name, icon: _icon));
                },
                child: const Text('Save'),
              ),
            ]),
          ),
        ),
      );
}
