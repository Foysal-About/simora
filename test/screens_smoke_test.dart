// Smoke test: pumps every screen on a small phone (360x740) with large text
// and fails on layout overflows or build exceptions. Network images/fonts are
// unavailable in tests, so errors from those are ignored.
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:simora/app.dart';
import 'package:simora/core/theme.dart';
import 'package:simora/data/local_store.dart';
import 'package:simora/data/models.dart';
import 'package:flutter/rendering.dart';
import 'package:simora/features/account/account_screen.dart';
import 'package:simora/features/account/shopping_history_screen.dart';
import 'package:simora/features/compare/compare_screen.dart';
import 'package:simora/features/offers/offers_screen.dart';
import 'package:simora/features/rewards/rewards_screen.dart';
import 'package:simora/services/order_alerts.dart';
import 'package:simora/features/account/address_screens.dart';
import 'package:simora/features/account/profile_screen.dart';
import 'package:simora/features/account/settings_screen.dart';
import 'package:simora/features/account/transactions_screen.dart';
import 'package:simora/features/account/wishlist_screen.dart';
import 'package:simora/features/admin/admin_categories.dart';
import 'package:simora/features/admin/admin_coupons.dart';
import 'package:simora/features/admin/admin_customers.dart';
import 'package:simora/features/admin/admin_delivery.dart';
import 'package:simora/features/admin/admin_notifications.dart';
import 'package:simora/features/admin/admin_orders.dart';
import 'package:simora/features/admin/admin_payments.dart';
import 'package:simora/features/admin/admin_products.dart';
import 'package:simora/features/admin/admin_shell.dart';
import 'package:simora/features/auth/login_screen.dart';
import 'package:simora/features/auth/register_screen.dart';
import 'package:simora/features/cart/cart_screen.dart';
import 'package:simora/features/checkout/checkout_screen.dart';
import 'package:simora/features/checkout/order_success_screen.dart';
import 'package:simora/features/checkout/payment_screens.dart';
import 'package:simora/features/explore/explore_screen.dart';
import 'package:simora/features/explore/search_screen.dart';
import 'package:simora/features/home/home_screen.dart';
import 'package:simora/features/notifications/notifications_screen.dart';
import 'package:simora/features/orders/invoice_screen.dart';
import 'package:simora/features/orders/order_detail_screen.dart';
import 'package:simora/features/orders/orders_screen.dart';
import 'package:simora/features/product/product_list_screen.dart';
import 'package:simora/features/product/product_screen.dart';
import 'package:simora/state/auth_controller.dart';
import 'package:simora/state/catalog_controller.dart';
import 'package:simora/state/notifications_controller.dart';
import 'package:simora/state/orders_controller.dart';
import 'package:simora/state/settings_controller.dart';
import 'package:simora/state/shopping_controller.dart';

bool _ignorable(String e) =>
    e.contains('MissingPluginException') ||
    e.contains('google_fonts') ||
    e.contains('GoogleFonts') ||
    e.contains('HTTP') ||
    e.contains('NetworkImage') ||
    e.contains('Failed host lookup') ||
    e.contains('SocketException');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('all screens render at 360dp with 1.3x text', (tester) async {
    late LocalStore store;
    late CatalogController catalog;
    late AuthController auth;
    late ShoppingController shopping;
    late OrdersController orders;
    late NotificationsController notifications;
    late SettingsController settings;
    await tester.runAsync(() async {
      store = LocalStore.at(Directory.systemTemp.createTempSync('simora'));
      settings = SettingsController(store);
      catalog = CatalogController(store);
      await catalog.load();
      notifications = NotificationsController(store);
      auth = AuthController(store);
      catalog.isAdmin = () => auth.isAdmin;
      shopping = ShoppingController(store, catalog);
      orders = OrdersController(store, catalog, notifications, auth)..seedDemo();
    });

    // Real glyph metrics: register Roboto (close to Inter) under every family the theme uses,
    // plus Lucide/Material icon fonts, instead of the square-glyph test font.
    await tester.runAsync(() async {
      final fonts = '${File(Platform.resolvedExecutable).parent.parent.parent.parent.path}/artifacts/material_fonts';
      final regular = File('$fonts/Roboto-Regular.ttf');
      if (!regular.existsSync()) return;
      final families = <String>{};
      void collect(TextTheme t) {
        for (final st in [t.displayLarge, t.headlineMedium, t.titleLarge, t.titleMedium, t.titleSmall, t.bodyLarge, t.bodyMedium, t.bodySmall, t.labelLarge, t.labelMedium, t.labelSmall]) {
          if (st?.fontFamily != null) families.add(st!.fontFamily!);
        }
      }
      collect(AppTheme.light().textTheme);
      for (final f in families) {
        final l = FontLoader(f);
        for (final w in ['Regular', 'Medium', 'Bold']) {
          final b = File('$fonts/Roboto-$w.ttf').readAsBytesSync();
          l.addFont(Future.value(ByteData.view(b.buffer)));
        }
        await l.load();
      }
      Future<void> loadFont(String family, String path) async {
        final f = File(path);
        if (!f.existsSync()) return;
        final b = f.readAsBytesSync();
        await (FontLoader(family)..addFont(Future.value(ByteData.view(b.buffer)))).load();
      }

      await loadFont('MaterialIcons', '$fonts/MaterialIcons-Regular.otf');
      final lucide = Directory('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev')
          .listSync()
          .where((d) => d.path.contains('lucide_icons_flutter-'))
          .firstOrNull;
      if (lucide != null) await loadFont('packages/lucide_icons_flutter/Lucide', '${lucide.path}/assets/lucide.ttf');
    });

    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final failures = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      final s = d.exceptionAsString();
      if (_ignorable(s) || _ignorable(d.toString())) return;
      final loc = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(d.toString())?.group(0) ?? '';
      failures.add('${s.split('\n').first} $loc');
    };

    Future<void> check(String name, Widget screen, {Future<void> Function()? prepare}) async {
      final before = failures.length;
      await tester.pumpWidget(RepaintBoundary(key: const ValueKey('shot'), child: MultiProvider(
        providers: [
          Provider.value(value: store),
          Provider.value(value: OrderAlerts()),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: catalog),
          ChangeNotifierProvider.value(value: notifications),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: shopping),
          ChangeNotifierProvider.value(value: orders),
          ChangeNotifierProvider(create: (_) => ShellTab()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: screen,
        ),
      )));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      if (prepare != null) await prepare();
      final shots = Platform.environment['SIMORA_SHOTS'];
      if (shots != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
        await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: 1.5);
          final png = await img.toByteData(format: ImageByteFormat.png);
          File('$shots/${name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_')}.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      final ex = tester.takeException();
      if (ex != null && !_ignorable('$ex')) failures.add('$ex'.split('\n').first);
      if (failures.length > before) {
        failures.insert(before, '--- $name');
      }
      await tester.pumpWidget(const SizedBox());
    }

    final p = catalog.products.firstWhere((x) => x.variants.isNotEmpty);
    shopping.addToCart(p, variant: p.variants.map((g) => g.options.first.label).join(' · '));
    shopping.toggleWish(p.id);
    shopping.markViewed(p.id);

    // Signed out
    await check('Home', const HomeScreen());
    await check('Explore', const ExploreScreen());
    await check('Search', const SearchScreen());
    await check('Product', ProductScreen(productId: p.id));
    await check('ProductList', ProductListScreen(title: 'Trending', products: catalog.trending.take(10).toList()));
    await check('Cart', const CartScreen());
    await check('Orders (signed out)', const OrdersScreen());
    await check('Account (signed out)', const AccountScreen());
    await check('Login', const LoginScreen());
    await check('Register', const RegisterScreen());

    // Customer
    expect(auth.login(demoCustomerEmail, demoPassword), isNull);
    final o = orders.forUser(auth.current!.id).first;
    await check('Account', const AccountScreen());
    await check('Orders', const OrdersScreen());
    await check('OrderDetail', OrderDetailScreen(orderId: o.id));
    await check('Invoice', InvoiceScreen(orderId: o.id));
    await check('OrderSuccess', OrderSuccessScreen(orderId: o.id));
    await check('Checkout', const CheckoutScreen());
    await check('Wallet', const WalletPaymentScreen(method: PaymentMethod.bkash, amount: 1234));
    await check('WalletNagad', const WalletPaymentScreen(method: PaymentMethod.nagad, amount: 1234), prepare: () async {
      // Asset images decode asynchronously; let them finish so the capture shows them.
      // Screenshot mode only: real async also lets pending network images fail loudly.
      if (Platform.environment['SIMORA_SHOTS'] == null) return;
      await tester.runAsync(() async {
        for (final el in find.byType(Image).evaluate()) {
          final img = (el.widget as Image).image;
          if (img is AssetImage || img is ResizeImage) await precacheImage(img, el);
        }
      });
      await tester.pump();
    });
    await check('CheckoutPayment', const CheckoutScreen(), prepare: () async {
      await tester.scrollUntilVisible(find.text('Cash on Delivery'), 300, scrollable: find.byType(Scrollable).first);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 120));
      await tester.pump(const Duration(milliseconds: 300));
    });
    await check('Wishlist', const WishlistScreen());
    await check('Recent', const RecentlyViewedScreen());
    await check('Addresses', const AddressListScreen());
    await check('AddressForm', const AddressFormScreen());
    await check('Profile', const ProfileScreen());
    await check('ChangePassword', const ChangePasswordScreen());
    await check('Transactions', const TransactionsScreen());
    await check('Settings', const SettingsScreen());
    await check('Notifications', const NotificationsScreen());
    shopping.toggleCompare(p.id);
    shopping.toggleCompare(catalog.products.firstWhere((x) => x.categoryId == p.categoryId && x.id != p.id).id);
    await check('Compare', const CompareScreen());
    await check('Offers', const OffersScreen());
    await check('Rewards', const RewardsScreen());
    await check('ShoppingHistory', const ShoppingHistoryScreen());

    // Admin
    auth.logout();
    expect(auth.login(demoAdminEmail, adminPassword), isNull);
    await check('AdminShell', const AdminShell());
    for (final (name, w) in <(String, Widget)>[
      ('AdminOrders', const AdminOrdersSection()),
      ('AdminDelivery', const AdminDeliverySection()),
      ('AdminProducts', const AdminProductsSection()),
      ('AdminCategories', const AdminCategoriesSection()),
      ('AdminCustomers', const AdminCustomersSection()),
      ('AdminPayments', const AdminPaymentsSection()),
      ('AdminCoupons', const AdminCouponsSection()),
      ('AdminNotifications', const AdminNotificationsSection()),
    ]) {
      await check(name, Scaffold(body: w));
    }
    await check('AdminOrderDetail', AdminOrderDetailScreen(orderId: o.id));
    await check('AdminCustomer', AdminCustomerDetailScreen(userId: o.userId));
    await check('ProductEditor', ProductEditorScreen(product: p));
    await check('CouponEditor', const CouponEditorScreen());

    FlutterError.onError = prev;
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
