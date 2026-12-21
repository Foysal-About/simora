import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme.dart';
import '../data/models.dart';

// Provider logos are trademarks of their owners (bKash Ltd., Nagad, Visa, Mastercard).
// They appear only to identify payment options; all payments in Simora are simulated.
// Sources: bKash logo via Wikimedia Commons, Nagad logo from nagad.com.bd,
// Visa/Mastercard logos via Wikimedia Commons.

const _bkashMark = 'assets/brands/bkash_mark.png';
const _nagadMark = 'assets/brands/nagad_mark.png';
const _bkashLogo = 'assets/brands/bkash_logo.png';
const _nagadLogo = 'assets/brands/nagad_logo.png';
const _visa = 'assets/brands/visa.png';
const _mastercard = 'assets/brands/mastercard.png';

/// Square payment-method badge on a white tile (logos stay legible in dark mode).
class PaymentLogo extends StatelessWidget {
  final PaymentMethod method;
  final double size;
  const PaymentLogo(this.method, {super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final inner = switch (method) {
      PaymentMethod.bkash => Image.asset(_bkashMark, fit: BoxFit.contain),
      PaymentMethod.nagad => Image.asset(_nagadMark, fit: BoxFit.contain),
      PaymentMethod.card => Icon(LucideIcons.creditCard, size: size * .52, color: const Color(0xFF1A1F71)),
      PaymentMethod.cod => Icon(LucideIcons.banknote, size: size * .55, color: const Color(0xFF15803D)),
    };
    return Semantics(
      label: method.label,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: method == PaymentMethod.cod ? const Color(0xFFEAF7EE) : Colors.white,
          borderRadius: BorderRadius.circular(size * .26),
          border: Border.all(color: context.colors.border),
        ),
        child: inner,
      ),
    );
  }
}

/// Full wordmark for bKash / Nagad gateway headers. Falls back to [PaymentLogo].
class WalletLogo extends StatelessWidget {
  final PaymentMethod method;
  final double height;
  const WalletLogo(this.method, {super.key, this.height = 40});

  @override
  Widget build(BuildContext context) => switch (method) {
        PaymentMethod.bkash => Image.asset(_bkashLogo, height: height, semanticLabel: 'bKash'),
        PaymentMethod.nagad => Image.asset(_nagadLogo, height: height, semanticLabel: 'Nagad'),
        _ => PaymentLogo(method, size: height),
      };
}

/// Visa or Mastercard logo by brand name; nothing for unknown brands.
class CardBrandLogo extends StatelessWidget {
  final String brand;
  final double height;
  const CardBrandLogo(this.brand, {super.key, this.height = 16});

  /// Brand from a (partial) card number: 4 → Visa, 51–55 / 22–27 → Mastercard.
  static String? brandOf(String digits) {
    if (digits.startsWith('4')) return 'Visa';
    final two = digits.length >= 2 ? int.tryParse(digits.substring(0, 2)) ?? 0 : 0;
    if ((two >= 51 && two <= 55) || (two >= 22 && two <= 27)) return 'Mastercard';
    return null;
  }

  @override
  Widget build(BuildContext context) => switch (brand) {
        'Visa' => Image.asset(_visa, height: height, semanticLabel: 'Visa'),
        'Mastercard' => Image.asset(_mastercard, height: height * 1.4, semanticLabel: 'Mastercard'),
        _ => const SizedBox.shrink(),
      };
}

/// "Visa · Mastercard" accepted-cards row.
class CardBrands extends StatelessWidget {
  final double height;
  const CardBrands({super.key, this.height = 12});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CardBrandLogo('Visa', height: height),
          const SizedBox(width: 6),
          CardBrandLogo('Mastercard', height: height),
        ],
      );
}
