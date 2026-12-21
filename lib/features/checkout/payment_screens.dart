import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_logo.dart';

/// Outcome of a simulated payment. Never contains full card numbers or PINs.
class PaymentResult {
  final bool success;
  final String detail; // e.g. "Visa •••• 4242"
  final String reference;
  final String message;
  const PaymentResult({required this.success, required this.detail, required this.reference, this.message = ''});
}

// ---------------------------------------------------------------- card (test mode)

/// Documented test cards. Anything else is rejected so real cards are never typed in.
const _testCards = {
  '4242424242424242': (brand: 'Visa', ok: true, hint: 'Success'),
  '5555555555554444': (brand: 'Mastercard', ok: true, hint: 'Success'),
  '4000000000000002': (brand: 'Visa', ok: false, hint: 'Declined'),
};

Future<PaymentResult?> showCardPaymentSheet(BuildContext context, {required int amount}) =>
    showAppSheet<PaymentResult>(context, builder: (_) => _CardSheet(amount: amount));

class _CardSheet extends StatefulWidget {
  final int amount;
  const _CardSheet({required this.amount});

  @override
  State<_CardSheet> createState() => _CardSheetState();
}

class _CardSheetState extends State<_CardSheet> {
  final _form = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _name = TextEditingController();
  final _expiry = TextEditingController();
  final _cvc = TextEditingController();
  bool _processing = false;

  @override
  void dispose() {
    for (final c in [_number, _name, _expiry, _cvc]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _digits => _number.text.replaceAll(' ', '');

  String? _validateNumber(String? _) {
    if (_digits.isEmpty) return 'Enter a test card number';
    if (!_testCards.containsKey(_digits)) return 'Only test cards are accepted in this demo';
    return null;
  }

  String? _validateExpiry(String? v) {
    final m = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(v ?? '');
    if (m == null) return 'MM/YY';
    final month = int.parse(m[1]!), year = 2000 + int.parse(m[2]!);
    if (month < 1 || month > 12) return 'Invalid month';
    final now = DateTime.now();
    if (DateTime(year, month + 1).isBefore(DateTime(now.year, now.month + 1))) return 'Card expired';
    return null;
  }

  Future<void> _pay() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _processing = true);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    final card = _testCards[_digits]!;
    final last4 = _digits.substring(_digits.length - 4);
    Navigator.pop(
      context,
      PaymentResult(
        success: card.ok,
        detail: '${card.brand} •••• $last4',
        reference: 'CARD-${randomCode(10)}',
        message: card.ok ? '' : 'Your card was declined by the issuer (simulated).',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_processing,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text('Card payment', style: context.text.titleMedium)),
                  Pill('TEST MODE', color: context.colors.warning, icon: LucideIcons.flaskConical),
                ]),
                const SizedBox(height: Gap.md),
                const SimulatedNote('Test mode — do not enter a real card. Only the test cards below work; nothing is charged.',
                    margin: EdgeInsets.zero),
                const SizedBox(height: Gap.md),
                Text('Use test card', style: context.text.bodySmall),
                const SizedBox(height: Gap.xs),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.xs,
                  children: [
                    for (final e in _testCards.entries)
                      ActionChip(
                        avatar: CardBrandLogo(e.value.brand, height: 10),
                        label: Text('${e.key.substring(12)} · ${e.value.hint}'),
                        onPressed: _processing
                            ? null
                            : () {
                                _number.text = _group(e.key);
                                _name.text = _name.text.isEmpty ? 'Test User' : _name.text;
                                _expiry.text = '12/${(DateTime.now().year + 3) % 100}';
                                _cvc.text = '123';
                                _form.currentState?.validate();
                              },
                      ),
                  ],
                ),
                const SizedBox(height: Gap.lg),
                TextFormField(
                  controller: _number,
                  enabled: !_processing,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(16), _CardNumberFormatter()],
                  decoration: InputDecoration(
                    labelText: 'Card number',
                    prefixIcon: const Icon(LucideIcons.creditCard, size: 18),
                    // Detected brand logo, updated as the number is typed.
                    suffixIcon: ValueListenableBuilder(
                      valueListenable: _number,
                      builder: (_, v, _) {
                        final brand = CardBrandLogo.brandOf(v.text.replaceAll(' ', ''));
                        return brand == null
                            ? const SizedBox.shrink()
                            : Padding(padding: const EdgeInsets.only(right: Gap.md), child: CardBrandLogo(brand, height: 14));
                      },
                    ),
                    suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                  ),
                  validator: _validateNumber,
                ),
                const SizedBox(height: Gap.md),
                TextFormField(
                  controller: _name,
                  enabled: !_processing,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Name on card'),
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Enter the name on card' : null,
                ),
                const SizedBox(height: Gap.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _expiry,
                        enabled: !_processing,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4), _ExpiryFormatter()],
                        decoration: const InputDecoration(labelText: 'Expiry (MM/YY)'),
                        validator: _validateExpiry,
                      ),
                    ),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: TextFormField(
                        controller: _cvc,
                        enabled: !_processing,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                        decoration: const InputDecoration(labelText: 'CVC'),
                        validator: (v) => (v ?? '').length < 3 ? '3–4 digits' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Gap.xl),
                FilledButton(
                  onPressed: _processing ? null : _pay,
                  child: _processing
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text('Pay ${money(widget.amount)}'),
                ),
                if (_processing) ...[
                  const SizedBox(height: Gap.sm),
                  Text('Contacting simulated card network…', textAlign: TextAlign.center, style: context.text.bodySmall),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _group(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && i % 4 == 0) b.write(' ');
    b.write(digits[i]);
  }
  return b.toString();
}

class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final t = _group(newValue.text.replaceAll(' ', ''));
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final d = newValue.text.replaceAll('/', '');
    final t = d.length > 2 ? '${d.substring(0, 2)}/${d.substring(2)}' : d;
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

// ---------------------------------------------------------------- bKash / Nagad

/// Full-screen simulated mobile-wallet gateway. Pops a [PaymentResult], or null if cancelled.
class WalletPaymentScreen extends StatefulWidget {
  final PaymentMethod method; // bkash or nagad
  final int amount;
  const WalletPaymentScreen({super.key, required this.method, required this.amount});

  @override
  State<WalletPaymentScreen> createState() => _WalletPaymentScreenState();
}

class _WalletPaymentScreenState extends State<WalletPaymentScreen> {
  static const demoCode = '123456';
  final _account = TextEditingController();
  final _code = TextEditingController();
  final _pin = TextEditingController();
  int _step = 0; // 0 account, 1 verification code, 2 PIN + confirm
  String? _error;
  bool _forceFail = false;
  bool _processing = false;

  @override
  void dispose() {
    for (final c in [_account, _code, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Color get _brand => walletColor(widget.method);

  String get _masked {
    final n = _account.text;
    return '${widget.method.label} ${n.substring(0, 3)}•••••${n.substring(8)}';
  }

  Future<void> _next() async {
    setState(() => _error = null);
    switch (_step) {
      case 0:
        if (!RegExp(r'^01[3-9]\d{8}$').hasMatch(_account.text)) {
          setState(() => _error = 'Enter a valid 11-digit number (01XXXXXXXXX)');
          return;
        }
        setState(() => _step = 1);
      case 1:
        if (_code.text != demoCode) {
          setState(() => _error = 'Incorrect verification code');
          return;
        }
        setState(() => _step = 2);
      case 2:
        if (!RegExp(r'^\d{4,5}$').hasMatch(_pin.text)) {
          setState(() => _error = 'PIN must be 4–5 digits');
          return;
        }
        FocusScope.of(context).unfocus();
        final detail = _masked;
        _pin.clear(); // the PIN is never kept
        setState(() => _processing = true);
        await Future<void>.delayed(const Duration(milliseconds: 1800));
        if (!mounted) return;
        Navigator.pop(
          context,
          PaymentResult(
            success: !_forceFail,
            detail: detail,
            reference: '${widget.method.name.toUpperCase()}${randomCode(10)}',
            message: _forceFail ? 'Insufficient balance (simulated failure).' : '',
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = ['Account', 'Verify', 'PIN'];
    return PopScope(
      canPop: !_processing,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: _brand,
          foregroundColor: Colors.white,
          // Theme title style sets its own colour; force white on the brand bar.
          titleTextStyle: context.text.titleMedium?.copyWith(color: Colors.white, fontSize: 17),
          title: Text('${widget.method.label} Payment'),
          leading: IconButton(
            tooltip: 'Cancel payment',
            icon: const Icon(LucideIcons.x),
            onPressed: _processing ? null : () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: Gap.xl),
            children: [
              Container(
                width: double.infinity,
                color: Colors.amber.shade100,
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
                child: Row(children: [
                  const Icon(LucideIcons.flaskConical, size: 16, color: Colors.black87),
                  const SizedBox(width: Gap.sm),
                  Expanded(
                    child: Text(
                      'SIMULATION — this is not the real ${widget.method.label}. No money moves. Do not use your real PIN.',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.black87),
                    ),
                  ),
                ]),
              ),
              // Wordmark on white, as on the provider's own checkout page.
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: Gap.lg),
                alignment: Alignment.center,
                child: WalletLogo(widget.method, height: 44),
              ),
              Divider(height: 1, color: _brand.withValues(alpha: .25)),
              Padding(
                padding: const EdgeInsets.all(Gap.lg),
                child: Row(children: [
                  PaymentLogo(widget.method, size: 48),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Merchant: Simora (Demo)', style: context.text.titleSmall),
                      Text('Simulated checkout', style: context.text.bodySmall),
                    ]),
                  ),
                  Text(money(widget.amount), style: context.text.titleLarge),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                child: Row(children: [
                  for (var i = 0; i < steps.length; i++) ...[
                    Expanded(
                      child: Column(children: [
                        Container(height: 4, decoration: BoxDecoration(color: i <= _step ? _brand : context.colors.border, borderRadius: BorderRadius.circular(2))),
                        const SizedBox(height: 4),
                        Text(steps[i], style: TextStyle(fontSize: 11, color: i <= _step ? _brand : context.colors.muted, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                    if (i < steps.length - 1) const SizedBox(width: Gap.sm),
                  ],
                ]),
              ),
              const SizedBox(height: Gap.xl),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                child: _processing ? _processingView() : _stepView(),
              ),
              const SizedBox(height: Gap.xl),
              SwitchListTile(
                value: _forceFail,
                onChanged: _processing ? null : (v) => setState(() => _forceFail = v),
                title: const Text('Simulate failure'),
                subtitle: const Text('Tester option: decline this payment'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _processingView() => Column(children: [
        const SizedBox(height: Gap.xl),
        CircularProgressIndicator(color: _brand),
        const SizedBox(height: Gap.lg),
        Text('Processing payment…', style: context.text.titleSmall),
        const SizedBox(height: 4),
        Text('Simulated gateway, please wait', style: context.text.bodySmall),
      ]);

  Widget _stepView() {
    final (label, hint, controller, obscure, max) = switch (_step) {
      0 => ('Your ${widget.method.label} account number', '01XXXXXXXXX', _account, false, 11),
      1 => ('Verification code sent to ${_account.text}', '6-digit code', _code, false, 6),
      _ => ('Enter PIN to confirm ${money(widget.amount)}', '4–5 digit PIN', _pin, true, 5),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: context.text.titleSmall),
        const SizedBox(height: Gap.sm),
        TextField(
          key: ValueKey(_step),
          controller: controller,
          autofocus: true,
          obscureText: obscure,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(max)],
          onSubmitted: (_) => _next(),
          decoration: InputDecoration(hintText: hint, errorText: _error),
        ),
        if (_step == 1) ...[
          const SizedBox(height: Gap.sm),
          Text('Demo code: $demoCode', style: TextStyle(color: _brand, fontWeight: FontWeight.w600)),
        ],
        if (_step == 2) ...[
          const SizedBox(height: Gap.sm),
          Text('Any 4–5 digits work. The PIN is never stored.', style: context.text.bodySmall),
        ],
        const SizedBox(height: Gap.xl),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _brand, foregroundColor: Colors.white),
          onPressed: _next,
          child: Text(switch (_step) { 0 => 'Continue', 1 => 'Verify', _ => 'Confirm payment' }),
        ),
        if (_step > 0)
          TextButton(
            onPressed: () => setState(() {
              _error = null;
              _step--;
            }),
            child: const Text('Back'),
          ),
      ],
    );
  }
}
