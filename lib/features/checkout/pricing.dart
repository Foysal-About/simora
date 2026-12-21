import '../../data/models.dart';

/// Standard delivery is free at or above this subtotal (BDT).
const freeShippingThreshold = 5000;

/// Delivery fee after coupon and free-shipping rules.
int shippingFee(DeliveryMethod m, int subtotal, Coupon? coupon) {
  if (coupon?.type == CouponType.freeShipping) return 0;
  if (m == DeliveryMethod.standard && subtotal >= freeShippingThreshold) return 0;
  return m.fee;
}
