import 'package:flutter/foundation.dart';

import '../core/format.dart';
import '../data/local_store.dart';
import '../data/models.dart';

/// In-app notifications. Broadcasts (userId == null) are visible to every user.
class NotificationsController extends ChangeNotifier {
  final LocalStore _store;
  List<AppNotification> _all = [];
  Set<String> _read = {}; // "userId:notificationId"
  Set<String> _hidden = {};

  NotificationsController(this._store) {
    _all = [for (final n in (_store.read('notifications') as List?) ?? const []) AppNotification.fromJson(n)];
    final meta = _store.read('notifications_meta') as Map<String, dynamic>?;
    _read = Set<String>.from(meta?['read'] ?? const []);
    _hidden = Set<String>.from(meta?['hidden'] ?? const []);
  }

  void _save() {
    _store.write('notifications', [for (final n in _all) n.toJson()]);
    _store.write('notifications_meta', {'read': _read.toList(), 'hidden': _hidden.toList()});
    notifyListeners();
  }

  /// Newest first.
  List<AppNotification> forUser(String? userId) {
    if (userId == null) return const [];
    final list = _all
        .where((n) => (n.userId == null || n.userId == userId) && !_hidden.contains('$userId:${n.id}'))
        .toList()
      ..sort((a, b) => b.at.compareTo(a.at));
    return list;
  }

  /// Promo/system messages (broadcast or targeted), newest first: the admin's sent history.
  List<AppNotification> get broadcasts => _all
      .where((n) => n.kind == NoticeKind.promo || n.kind == NoticeKind.system)
      .toList()
    ..sort((a, b) => b.at.compareTo(a.at));

  bool isRead(String userId, AppNotification n) => _read.contains('$userId:${n.id}');
  int unreadCount(String? userId) => userId == null ? 0 : forUser(userId).where((n) => !isRead(userId, n)).length;

  void markRead(String userId, AppNotification n) {
    if (_read.add('$userId:${n.id}')) _save();
  }

  void markAllRead(String userId) {
    for (final n in forUser(userId)) {
      _read.add('$userId:${n.id}');
    }
    _save();
  }

  void dismiss(String userId, AppNotification n) {
    _hidden.add('$userId:${n.id}');
    _save();
  }

  void clearAll(String userId) {
    for (final n in forUser(userId)) {
      _hidden.add('$userId:${n.id}');
    }
    _save();
  }

  /// [save] false lets batch callers (delivery engine) persist once.
  void push({
    String? userId,
    required String title,
    required String body,
    NoticeKind kind = NoticeKind.system,
    String? orderId,
    DateTime? at,
    bool save = true,
  }) {
    _all.add(AppNotification(
      id: newId('n'),
      userId: userId,
      title: title,
      body: body,
      kind: kind,
      at: at ?? DateTime.now(),
      orderId: orderId,
    ));
    if (_all.length > 500) _all.removeRange(0, _all.length - 500);
    if (save) _save();
  }

  void flush() => _save();

  void reset() {
    _all = [];
    _read = {};
    _hidden = {};
    notifyListeners();
  }
}
