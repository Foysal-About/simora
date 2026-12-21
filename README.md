# Simora

Demo marketplace app built with Flutter. Everything is simulated: no real payments, no real deliveries.

## Run

```
flutter pub get
flutter run
```

Product images load from `cdn.dummyjson.com`, so the device needs internet.

## Demo accounts

| Role     | Email              | Password    |
|----------|--------------------|-------------|
| Customer | demo@simora.app    | demo1234    |
| Admin    | admin@simora.app   | admin1234   |

The admin console is under **Account → Admin console** when signed in as admin.

## How it works

- **Local-first.** All data lives on the device (`lib/data/local_store.dart`, JSON files in app documents). The seed catalog is `assets/data/catalog.json`.
- **State:** `provider` + `ChangeNotifier` controllers in `lib/state/`. Screens are in `lib/features/`, shared widgets in `lib/widgets/`.
- **Delivery simulation:** `lib/state/delivery_engine.dart` derives order progress from timestamps and the admin-configured step intervals. When the app reopens, missed steps are applied with their original scheduled times, so orders keep moving while the app is closed.
- **Payments:** card checkout accepts only test cards (`4242 4242 4242 4242` succeeds, `4000 0000 0000 0002` is declined). bKash/Nagad are mock gateway screens with a demo verification code. Nothing is charged and card numbers are not stored.
- **Order alerts:** because delivery outcomes are deterministic per order, every future status change is scheduled as a local OS notification (`lib/services/order_alerts.dart`). They fire even when the app is closed. No push server is used.
- **Loyalty:** 1 point per ৳100 is credited on delivery, multiplied by tier (Bronze, Silver, Gold). Points are redeemable at checkout (1 pt = ৳1, max 20% of subtotal) and reversed on refunds. Rules are in `lib/state/loyalty.dart`.
- **Delivery map:** order tracking shows a drawn, simulated city map with the rider moving along the route. No map SDK or network is used.
- **Reset:** Account → Settings → Reset demo data, or the Admin console.

Payment logos in `assets/brands/` are trademarks of bKash, Nagad, Visa and Mastercard, used only to label payment options in this demo.

Simora is intentionally backend-free: no servers, APIs or cloud databases.
