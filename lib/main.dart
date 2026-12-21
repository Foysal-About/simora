import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/local_store.dart';
import 'state/auth_controller.dart';
import 'state/catalog_controller.dart';
import 'state/notifications_controller.dart';
import 'state/orders_controller.dart';
import 'state/settings_controller.dart';
import 'state/shopping_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final store = await LocalStore.open();
  final settings = SettingsController(store);
  final catalog = CatalogController(store);
  await catalog.load();
  final notifications = NotificationsController(store);
  final auth = AuthController(store);
  catalog.isAdmin = () => auth.isAdmin;
  final shopping = ShoppingController(store, catalog);
  final orders = OrdersController(store, catalog, notifications, auth)..seedDemo();
  orders.start();

  runApp(MultiProvider(
    providers: [
      Provider.value(value: store),
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: catalog),
      ChangeNotifierProvider.value(value: notifications),
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: shopping),
      ChangeNotifierProvider.value(value: orders),
      ChangeNotifierProvider(create: (_) => ShellTab()),
    ],
    child: const SimoraApp(),
  ));
}
