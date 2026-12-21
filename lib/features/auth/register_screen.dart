import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';

/// Pops with `true` after a successful registration (user is signed in).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _terms = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    setState(() => _error = null);
    final valid = _form.currentState!.validate();
    if (!valid) return;
    if (!_terms) {
      setState(() => _error = 'Please accept the terms to continue');
      return;
    }
    FocusScope.of(context).unfocus();
    final err = context.read<AuthController>().register(
          name: _name.text,
          email: _email.text,
          phone: _phone.text,
          password: _password.text,
        );
    if (err != null) {
      haptic(context, strong: true);
      setState(() => _error = err);
      return;
    }
    haptic(context);
    toast(context, 'Account created. Welcome to Simora!');
    Navigator.pop(context, true);
  }

  void _showTerms() => showAppSheet(
        context,
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Terms of use', style: c.text.titleMedium),
                const SizedBox(height: Gap.md),
                for (final t in const [
                  'Simora is a demo marketplace built for showcasing a shopping experience.',
                  'No real money is charged. Card, bKash and Nagad payments are simulated; never enter real financial details.',
                  'Orders are not fulfilled. Couriers, tracking numbers and delivery updates are simulated.',
                  'Your account and data are stored only on this device and can be wiped with "Reset demo data".',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(padding: EdgeInsets.only(top: 7), child: Icon(Icons.circle, size: 5)),
                        const SizedBox(width: Gap.sm),
                        Expanded(child: Text(t, style: c.text.bodyMedium)),
                      ],
                    ),
                  ),
                const SizedBox(height: Gap.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      setState(() => _terms = true);
                      Navigator.pop(c);
                    },
                    child: const Text('I agree'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xl),
            children: [
              Text('Join Simora', style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: Gap.xs),
              Text('Create an account to place demo orders and track deliveries.',
                  style: context.text.bodyMedium?.copyWith(color: context.colors.muted)),
              const SizedBox(height: Gap.xl),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: const InputDecoration(hintText: 'Full name', prefixIcon: Icon(LucideIcons.user, size: 18)),
                validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(hintText: 'Email address', prefixIcon: Icon(LucideIcons.mail, size: 18)),
                validator: (v) => (v ?? '').trim().contains(RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')) ? null : 'Enter a valid email',
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.telephoneNumber],
                maxLength: 11,
                decoration: const InputDecoration(
                  hintText: 'Mobile number (01XXXXXXXXX)',
                  counterText: '',
                  prefixIcon: Icon(LucideIcons.phone, size: 18),
                ),
                validator: (v) => RegExp(r'^01[3-9]\d{8}$').hasMatch((v ?? '').trim()) ? null : 'Enter an 11-digit number starting with 01',
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  hintText: 'Password (min 6 characters)',
                  prefixIcon: const Icon(LucideIcons.lock, size: 18),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff, size: 18),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v ?? '').length < 6 ? 'Use at least 6 characters' : null,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _confirm,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(hintText: 'Confirm password', prefixIcon: Icon(LucideIcons.lock, size: 18)),
                validator: (v) => v != _password.text ? 'Passwords do not match' : null,
              ),
              const SizedBox(height: Gap.sm),
              Row(
                children: [
                  Checkbox(value: _terms, onChanged: (v) => setState(() => _terms = v ?? false)),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('I agree to the '),
                        GestureDetector(
                          onTap: _showTerms,
                          child: Text('demo terms of use',
                              style: TextStyle(fontWeight: FontWeight.w600, decoration: TextDecoration.underline, color: context.scheme.onSurface)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: Gap.sm),
                Text(_error!, style: TextStyle(color: context.scheme.error, fontSize: 13)),
              ],
              const SizedBox(height: Gap.lg),
              FilledButton(onPressed: _submit, child: const Text('Create account')),
              const SizedBox(height: Gap.md),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Already have an account? Sign in')),
            ],
          ),
        ),
      ),
    );
  }
}
