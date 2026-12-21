import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/auth_controller.dart';
import '../../widgets/common.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final err = context.read<AuthController>().login(_email.text, _password.text);
    if (err != null) {
      haptic(context, strong: true);
      setState(() => _error = err);
      return;
    }
    haptic(context);
    final name = context.read<AuthController>().current!.name.split(' ').first;
    toast(context, 'Welcome back, $name');
    Navigator.pop(context);
  }

  void _fill(String email, String password) {
    haptic(context);
    setState(() {
      _email.text = email;
      _password.text = password;
      _error = null;
    });
  }

  Future<void> _register() async {
    final ok = await push<bool>(context, const RegisterScreen());
    if (ok == true && mounted) Navigator.pop(context);
  }

  void _forgot() => showAppSheet(
        context,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Forgot password?', style: c.text.titleMedium),
                const SizedBox(height: Gap.sm),
                Text(
                  'Simora is a demo marketplace, so no reset emails are sent. '
                  'Accounts live only on this device. Use one of the demo accounts below, '
                  'or create a new account in seconds.',
                  style: c.text.bodyMedium?.copyWith(color: c.colors.muted),
                ),
                const SizedBox(height: Gap.lg),
                _DemoRow(
                  label: 'Customer',
                  email: demoCustomerEmail,
                  password: demoPassword,
                  onTap: () {
                    Navigator.pop(c);
                    _fill(demoCustomerEmail, demoPassword);
                  },
                ),
                const SizedBox(height: Gap.sm),
                _DemoRow(
                  label: 'Admin',
                  email: demoAdminEmail,
                  password: adminPassword,
                  onTap: () {
                    Navigator.pop(c);
                    _fill(demoAdminEmail, adminPassword);
                  },
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xl),
            children: [
              const _Brand(),
              const SizedBox(height: Gap.xl),
              Text('Sign in', style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: Gap.xs),
              Text('Shop, track orders and save your favourites.', style: context.text.bodyMedium?.copyWith(color: context.colors.muted)),
              const SizedBox(height: Gap.xl),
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
                controller: _password,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Password',
                  prefixIcon: const Icon(LucideIcons.lock, size: 18),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    icon: Icon(_obscure ? LucideIcons.eye : LucideIcons.eyeOff, size: 18),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: _forgot, child: const Text('Forgot password?')),
              ),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(Gap.md),
                  decoration: BoxDecoration(
                    color: context.scheme.error.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(Gap.radiusSm),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.circleAlert, size: 16, color: context.scheme.error),
                      const SizedBox(width: Gap.sm),
                      Expanded(child: Text(_error!, style: TextStyle(color: context.scheme.error, fontSize: 13))),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.md),
              ],
              FilledButton(onPressed: _submit, child: const Text('Sign in')),
              const SizedBox(height: Gap.md),
              OutlinedButton(onPressed: _register, child: const Text('Create account')),
              const SizedBox(height: Gap.xl),
              Text('DEMO ACCOUNTS', style: context.text.labelSmall?.copyWith(color: context.colors.muted, letterSpacing: .8)),
              const SizedBox(height: Gap.sm),
              _DemoRow(label: 'Customer', email: demoCustomerEmail, password: demoPassword, onTap: () => _fill(demoCustomerEmail, demoPassword)),
              const SizedBox(height: Gap.sm),
              _DemoRow(label: 'Admin', email: demoAdminEmail, password: adminPassword, onTap: () => _fill(demoAdminEmail, adminPassword)),
              const SizedBox(height: Gap.sm),
              Text('Tap an account to fill in its credentials.', style: context.text.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: context.scheme.primary, borderRadius: BorderRadius.circular(Gap.radius)),
            child: Icon(LucideIcons.shoppingBag, color: context.scheme.onPrimary, size: 20),
          ),
          const SizedBox(width: Gap.md),
          Text('Simora', style: context.text.titleLarge?.copyWith(letterSpacing: -.3)),
        ],
      );
}

class _DemoRow extends StatelessWidget {
  final String label, email, password;
  final VoidCallback onTap;
  const _DemoRow({required this.label, required this.email, required this.password, required this.onTap});

  @override
  Widget build(BuildContext context) => Panel(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.md),
        onTap: onTap,
        child: Row(
          children: [
            Icon(label == 'Admin' ? LucideIcons.shieldCheck : LucideIcons.user, size: 18),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.text.titleSmall),
                  Text('$email · $password', style: context.text.bodySmall, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Icon(LucideIcons.chevronRight, size: 16, color: context.colors.muted),
          ],
        ),
      );
}
