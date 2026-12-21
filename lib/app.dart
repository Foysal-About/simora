import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/local_store.dart';
import 'features/account/account_screen.dart';
import 'features/cart/cart_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/home/home_screen.dart';
import 'features/orders/order_detail_screen.dart';
import 'features/orders/orders_screen.dart';
import 'services/order_alerts.dart';
import 'state/auth_controller.dart';
import 'state/catalog_controller.dart';
import 'state/notifications_controller.dart';
import 'state/orders_controller.dart';
import 'state/settings_controller.dart';
import 'state/shopping_controller.dart';
import 'widgets/common.dart';

/// Selected bottom-nav tab. Screens call `context.read<ShellTab>().go(ShellTab.orders)`.
class ShellTab extends ValueNotifier<int> {
  static const home = 0, explore = 1, cart = 2, orders = 3, account = 4;
  ShellTab() : super(home);

  /// Optional category to open Explore with; consumed by ExploreScreen.
  String? exploreCategory;

  void go(int tab, {String? category}) {
    exploreCategory = category ?? exploreCategory;
    value = tab;
    notifyListeners(); // re-notify even when tab unchanged (e.g. new category)
  }
}

/// Root navigator, used to open an order from a notification tap.
final navigatorKey = GlobalKey<NavigatorState>();

class SimoraApp extends StatelessWidget {
  const SimoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.select<SettingsController, ThemeMode>((s) => s.themeMode);
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Simora',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: mode,
      home: const RootShell(),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final alerts = context.read<OrderAlerts>();
    void open(String id) {
      if (context.read<OrdersController>().byId(id) == null) return;
      navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: id)));
    }

    alerts.onOpenOrder = open;
    final launchId = alerts.launchOrderId;
    if (launchId != null) {
      alerts.launchOrderId = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => open(launchId));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Catch up on deliveries that "happened" while the app was in the background.
    if (state == AppLifecycleState.resumed) context.read<OrdersController>().tick();
  }

  static const _pages = [HomeScreen(), ExploreScreen(), CartScreen(), OrdersScreen(), AccountScreen()];

  @override
  Widget build(BuildContext context) {
    final tab = context.watch<ShellTab>();
    final cartCount = context.select<ShoppingController, int>((s) => s.cartCount);
    final userId = context.select<AuthController, String?>((a) => a.current?.id);
    final activeOrders = context.select<OrdersController, int>((o) => o.forUser(userId).where((x) => x.status.isActive).length);
    return PopScope(
      canPop: tab.value == ShellTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) tab.go(ShellTab.home); // Android back: return to Home before exiting
      },
      child: Scaffold(
        extendBody: true, // tabs scroll under the glass nav bar
        body: IndexedStack(index: tab.value, children: _pages),
        bottomNavigationBar: Glass(
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedIndex: tab.value,
            onDestinationSelected: (i) => tab.go(i),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              const NavigationDestination(icon: Icon(LucideIcons.house), label: 'Home'),
              const NavigationDestination(icon: Icon(LucideIcons.search), label: 'Explore'),
              NavigationDestination(
                icon: Badge(isLabelVisible: cartCount > 0, label: Text('$cartCount'), child: const Icon(LucideIcons.shoppingCart)),
                label: 'Cart',
              ),
              NavigationDestination(
                icon: Badge(isLabelVisible: activeOrders > 0, smallSize: 8, child: const Icon(LucideIcons.package)),
                label: 'Orders',
              ),
              const NavigationDestination(icon: Icon(LucideIcons.user), label: 'Account'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Wipes all local data and re-seeds the demo marketplace.
Future<void> resetDemoData(BuildContext context) async {
  final store = context.read<LocalStore>();
  final catalog = context.read<CatalogController>();
  final auth = context.read<AuthController>();
  final shopping = context.read<ShoppingController>();
  final notifications = context.read<NotificationsController>();
  final orders = context.read<OrdersController>();
  final tab = context.read<ShellTab>();
  store.wipe();
  context.read<SettingsController>().persist(); // keep theme/haptics across reset
  notifications.reset();
  orders.reset();
  shopping.reset();
  await catalog.reset();
  auth.reset();
  orders.seedDemo();
  tab.go(ShellTab.home);
}
