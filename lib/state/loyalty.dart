// Loyalty programme rules. Pure functions so UI and controllers agree.
//
// Earn: 1 point per ৳100 paid, times the tier multiplier, credited on delivery.
// Redeem: 1 point = ৳1 off, minimum 100 points, at most 20% of the subtotal.

enum Tier {
  bronze('Bronze', 0, 1.0),
  silver('Silver', 1000, 1.25),
  gold('Gold', 5000, 1.5);

  final String label;
  final int threshold; // lifetime points needed
  final double multiplier;
  const Tier(this.label, this.threshold, this.multiplier);

  Tier? get next => this == gold ? null : Tier.values[index + 1];
}

const signupBonus = 100;
const minRedeem = 100;
const maxRedeemShare = .20;

Tier tierFor(int lifetimePoints) =>
    Tier.values.lastWhere((t) => lifetimePoints >= t.threshold, orElse: () => Tier.bronze);

/// 0..1 progress towards the next tier.
double tierProgress(int lifetimePoints) {
  final t = tierFor(lifetimePoints);
  final n = t.next;
  if (n == null) return 1;
  return ((lifetimePoints - t.threshold) / (n.threshold - t.threshold)).clamp(0, 1).toDouble();
}

int pointsToEarn(int amountPaid, Tier tier) => (amountPaid / 100 * tier.multiplier).floor();

/// Most points usable on an order of [subtotal] with [balance] available.
int maxRedeemable(int balance, int subtotal) {
  final cap = (subtotal * maxRedeemShare).floor();
  final v = balance < cap ? balance : cap;
  return v < minRedeem ? 0 : v;
}
