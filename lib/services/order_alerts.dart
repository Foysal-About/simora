import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';

/// OS-level notifications for simulated order updates.
///
/// Delivery outcomes are deterministic (see delivery_engine.dart), so every
/// future status change is known in advance. We schedule them with the OS,
/// which shows them on time even when the app is closed. Nothing leaves the device.
class OrderAlerts {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  String _lastSignature = '';

  /// Called when the user taps a notification while the app is running.
  void Function(String orderId)? onOpenOrder;

  /// Order id from the notification that launched the app, if any.
  String? launchOrderId;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'order_updates',
      'Order updates',
      channelDescription: 'Simulated delivery progress for your orders',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentList: true, presentSound: true),
  );

  Future<void> init() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Ask for permission later, when the user has an order to follow.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) {
          final id = r.payload;
          if (id != null && id.isNotEmpty) onOpenOrder?.call(id);
        },
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) launchOrderId = launch!.notificationResponse?.payload;
      _ready = true;
    } catch (e) {
      // Unsupported platform or tests: the app works without OS alerts.
      debugPrint('OrderAlerts disabled: $e');
    }
  }

  Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? false;
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
    }
    return false;
  }

  /// Replaces pending alerts with [events]. No-op when nothing changed.
  Future<void> sync(
    List<(Order, StatusEvent)> events,
    String Function(OrderStatus, Order) titleFor, {
    required bool enabled,
  }) async {
    if (!_ready) return;
    final soon = DateTime.now().add(const Duration(seconds: 2));
    // iOS keeps at most 64 pending notifications.
    final upcoming = enabled ? events.where((e) => e.$2.at.isAfter(soon)).take(50).toList() : const <(Order, StatusEvent)>[];
    final signature = [for (final (o, e) in upcoming) '${o.id}:${e.status.name}:${e.at.millisecondsSinceEpoch}'].join('|');
    if (signature == _lastSignature) return;
    _lastSignature = signature;
    try {
      await _plugin.cancelAllPendingNotifications();
      for (var i = 0; i < upcoming.length; i++) {
        final (o, e) = upcoming[i];
        await _plugin.zonedSchedule(
          id: 1000 + i,
          title: titleFor(e.status, o),
          body: '${e.note.isEmpty ? e.status.label : e.note} · ${o.id} (simulated)',
          scheduledDate: tz.TZDateTime.from(e.at, tz.UTC),
          notificationDetails: _details,
          // Inexact: no exact-alarm permission needed; Android may delay a little.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: o.id,
        );
      }
    } catch (e) {
      _lastSignature = ''; // retry on next change
      debugPrint('Scheduling order alerts failed: $e');
    }
  }
}
