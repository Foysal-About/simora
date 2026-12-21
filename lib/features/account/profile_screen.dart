import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: context.read<AuthController>().current?.name);
  late final _phone = TextEditingController(text: context.read<AuthController>().current?.phone);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    context.read<AuthController>().updateProfile(name: _name.text, phone: _phone.text);
    haptic(context);
    toast(context, 'Profile updated');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().current;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const EmptyState(icon: LucideIcons.user, title: 'Not signed in', message: 'Sign in to edit your profile.'),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: context.scheme.primary,
                  child: Text(user.initials, style: TextStyle(color: context.scheme.onPrimary, fontWeight: FontWeight.w700, fontSize: 22)),
                ),
              ),
              const SizedBox(height: Gap.sm),
              Center(child: Text('Member since ${dateShort(user.createdAt)}', style: context.text.bodySmall)),
              const SizedBox(height: Gap.xl),
              const _Label('Full name'),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null,
              ),
              const SizedBox(height: Gap.lg),
              const _Label('Mobile number'),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                maxLength: 11,
                decoration: const InputDecoration(counterText: '', hintText: '01XXXXXXXXX'),
                validator: (v) => RegExp(r'^01[3-9]\d{8}$').hasMatch((v ?? '').trim()) ? null : 'Enter an 11-digit number starting with 01',
              ),
              const SizedBox(height: Gap.lg),
              const _Label('Email'),
              TextFormField(
                initialValue: user.email,
                readOnly: true,
                enabled: false,
                decoration: const InputDecoration(suffixIcon: Icon(LucideIcons.lock, size: 16)),
              ),
              const SizedBox(height: Gap.xs),
              Text('Email can\'t be changed.', style: context.text.bodySmall),
              const SizedBox(height: Gap.xl),
              Panel(
                margin: EdgeInsets.zero,
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(LucideIcons.keyRound, size: 20),
                  title: const Text('Change password'),
                  trailing: Icon(LucideIcons.chevronRight, size: 16, color: context.colors.muted),
                  onTap: () => push(context, const ChangePasswordScreen()),
                ),
              ),
              const SizedBox(height: Gap.xl),
              FilledButton(onPressed: _save, child: const Text('Save changes')),
            ],
          ),
        ),
      ),
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final err = context.read<AuthController>().changePassword(_current.text, _new.text);
    if (err != null) {
      haptic(context, strong: true);
      setState(() => _error = err);
      return;
    }
    FocusScope.of(context).unfocus();
    haptic(context);
    toast(context, 'Password changed');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String hint) => InputDecoration(
          hintText: hint,
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Show passwords' : 'Hide passwords',
            icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff, size: 18),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              TextFormField(
                controller: _current,
                obscureText: _obscure,
                textInputAction: TextInputAction.next,
                decoration: deco('Current password'),
                validator: (v) => (v ?? '').isEmpty ? 'Enter your current password' : null,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _new,
                obscureText: _obscure,
                textInputAction: TextInputAction.next,
                decoration: deco('New password (min 6 characters)'),
                validator: (v) {
                  if ((v ?? '').length < 6) return 'Use at least 6 characters';
                  if (v == _current.text) return 'New password must be different';
                  return null;
                },
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _confirm,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: deco('Confirm new password'),
                validator: (v) => v != _new.text ? 'Passwords do not match' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: Gap.md),
                Text(_error!, style: TextStyle(color: context.scheme.error, fontSize: 13)),
              ],
              const SizedBox(height: Gap.xl),
              FilledButton(onPressed: _submit, child: const Text('Update password')),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: Text(text, style: context.text.titleSmall),
      );
}
