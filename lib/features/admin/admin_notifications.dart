import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/notifications_controller.dart';
import '../../widgets/common.dart';
import 'admin_common.dart';

class AdminNotificationsSection extends StatefulWidget {
  const AdminNotificationsSection({super.key});

  @override
  State<AdminNotificationsSection> createState() => _AdminNotificationsSectionState();
}

class _AdminNotificationsSectionState extends State<AdminNotificationsSection> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  NoticeKind _kind = NoticeKind.promo;
  String? _target; // null = everyone

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _send() {
    if (!_form.currentState!.validate()) return;
    if (!context.read<AuthController>().isAdmin) return toast(context, 'Admin permission required');
    context.read<NotificationsController>().push(userId: _target, title: _title.text.trim(), body: _body.text.trim(), kind: _kind);
    final who = _target == null ? 'all users' : context.read<AuthController>().userById(_target!)?.name ?? 'customer';
    _title.clear();
    _body.clear();
    FocusScope.of(context).unfocus();
    toast(context, 'Notification sent to $who');
  }

  @override
  Widget build(BuildContext context) {
    final users = context.watch<AuthController>().users;
    final history = context.watch<NotificationsController>().broadcasts;
    return ListView(
      padding: const EdgeInsets.only(bottom: Gap.xxl),
      children: [
        const AdminLabel('Compose'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              DropdownButtonFormField<String?>(
                initialValue: _target,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Send to'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Everyone')),
                  for (final u in users) DropdownMenuItem(value: u.id, child: Text('${u.name} · ${u.email}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _target = v),
              ),
              const SizedBox(height: Gap.md),
              SegmentedButton<NoticeKind>(
                segments: const [
                  ButtonSegment(value: NoticeKind.promo, label: Text('Promo'), icon: Icon(LucideIcons.tag, size: 16)),
                  ButtonSegment(value: NoticeKind.system, label: Text('System'), icon: Icon(LucideIcons.bell, size: 16)),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _title,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Title', counterText: ''),
                validator: requiredText,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _body,
                minLines: 2,
                maxLines: 4,
                maxLength: 240,
                decoration: const InputDecoration(labelText: 'Message'),
                validator: requiredText,
              ),
              const SizedBox(height: Gap.sm),
              FilledButton.icon(onPressed: _send, icon: const Icon(LucideIcons.send, size: 18), label: const Text('Send notification')),
            ]),
          ),
        ),
        AdminLabel('Broadcast history (${history.length})'),
        if (history.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(horizontal: Gap.lg), child: Text('No broadcasts sent yet', style: context.text.bodySmall))
        else
          for (final n in history)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: context.colors.subtle,
                child: Icon(n.kind == NoticeKind.promo ? LucideIcons.tag : LucideIcons.bell, size: 18, color: context.scheme.onSurface),
              ),
              title: Text(n.title),
              subtitle: Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: Text(ago(n.at), style: context.text.bodySmall),
            ),
      ],
    );
  }
}
