import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../core/format.dart';
import '../data/local_store.dart';
import '../data/models.dart';
import 'loyalty.dart';

/// Demo credentials shown on the login screen.
const demoCustomerEmail = 'demo@simora.app';
const demoAdminEmail = 'admin@simora.app';
const demoPassword = 'demo1234';
const adminPassword = 'admin1234';

class AuthController extends ChangeNotifier {
  final LocalStore _store;
  List<AppUser> users = [];
  String? _currentId;

  AuthController(this._store) {
    users = [for (final u in (_store.read('users') as List?) ?? const []) AppUser.fromJson(u)];
    _currentId = (_store.read('session') as Map<String, dynamic>?)?['userId'];
    if (users.isEmpty) _seed();
    if (current == null || current!.blocked) _currentId = null;
  }

  AppUser? get current => _currentId == null ? null : userById(_currentId!);
  bool get isSignedIn => current != null;
  bool get isAdmin => current?.isAdmin ?? false;
  List<AppUser> get customers => users.where((u) => u.role == Role.customer).toList();

  AppUser? userById(String id) {
    for (final u in users) {
      if (u.id == id) return u;
    }
    return null;
  }

  static String _hash(String salt, String password) => sha256.convert(utf8.encode('$salt:$password')).toString();

  void _save() {
    _store.write('users', [for (final u in users) u.toJson()]);
    _store.write('session', {'userId': _currentId});
    notifyListeners();
  }

  AppUser _make(String name, String email, String phone, String password, {Role role = Role.customer, DateTime? createdAt}) {
    final salt = randomCode(16);
    return AppUser(
      id: newId('u'),
      name: name,
      email: email.trim().toLowerCase(),
      phone: phone,
      passwordHash: _hash(salt, password),
      salt: salt,
      role: role,
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  void _seed() {
    final now = DateTime.now();
    final admin = _make('Simora Admin', demoAdminEmail, '01700000000', adminPassword, role: Role.admin, createdAt: now.subtract(const Duration(days: 120)));
    final demo = _make('Ayesha Rahman', demoCustomerEmail, '01711223344', demoPassword, createdAt: now.subtract(const Duration(days: 60)))
      ..addresses = [
        Address(id: newId('a'), label: 'Home', name: 'Ayesha Rahman', phone: '01711223344', line: 'House 12, Road 5', area: 'Dhanmondi', city: 'Dhaka', isDefault: true),
        Address(id: newId('a'), label: 'Office', name: 'Ayesha Rahman', phone: '01711223344', line: 'Level 8, Gulshan Tower', area: 'Gulshan 1', city: 'Dhaka'),
      ];
    const others = [
      ['Tanvir Hasan', 'tanvir@example.com', '01812345678', 'Mirpur 10', 'Dhaka'],
      ['Nusrat Jahan', 'nusrat@example.com', '01912345678', 'Agrabad', 'Chattogram'],
      ['Rafiq Islam', 'rafiq@example.com', '01612345678', 'Zindabazar', 'Sylhet'],
      ['Mehedi Karim', 'mehedi@example.com', '01512345678', 'Uttara Sector 7', 'Dhaka'],
      ['Sadia Afrin', 'sadia@example.com', '01312345678', 'Shaheb Bazar', 'Rajshahi'],
    ];
    _credit(demo, signupBonus, PointsKind.bonus, 'Welcome bonus', at: demo.createdAt);
    users = [admin, demo];
    for (var i = 0; i < others.length; i++) {
      final o = others[i];
      users.add(_make(o[0], o[1], o[2], demoPassword, createdAt: now.subtract(Duration(days: 50 - i * 7)))
        ..addresses = [
          Address(id: newId('a'), label: 'Home', name: o[0], phone: o[2], line: 'House ${10 + i}, Road ${3 + i}', area: o[3], city: o[4], isDefault: true),
        ]);
    }
    _save();
  }

  /// Returns an error message, or null on success.
  String? login(String email, String password) {
    final e = email.trim().toLowerCase();
    final u = users.where((u) => u.email == e).firstOrNull;
    if (u == null || u.passwordHash != _hash(u.salt, password)) return 'Incorrect email or password';
    if (u.blocked) return 'This account has been suspended by the admin';
    _currentId = u.id;
    _save();
    return null;
  }

  String? register({required String name, required String email, required String phone, required String password}) {
    final e = email.trim().toLowerCase();
    if (users.any((u) => u.email == e)) return 'An account with this email already exists';
    final u = _make(name.trim(), e, phone.trim(), password);
    _credit(u, signupBonus, PointsKind.bonus, 'Welcome bonus');
    users.add(u);
    _currentId = u.id;
    _save();
    return null;
  }

  void logout() {
    _currentId = null;
    _save();
  }

  void updateProfile({required String name, required String phone}) {
    final u = current;
    if (u == null) return;
    u
      ..name = name.trim()
      ..phone = phone.trim();
    _save();
  }

  String? changePassword(String oldPw, String newPw) {
    final u = current;
    if (u == null) return 'Not signed in';
    if (u.passwordHash != _hash(u.salt, oldPw)) return 'Current password is incorrect';
    u.passwordHash = _hash(u.salt, newPw);
    _save();
    return null;
  }

  // -------------------------------------------------------------- addresses

  void saveAddress(Address a) {
    final u = current;
    if (u == null) return;
    final i = u.addresses.indexWhere((x) => x.id == a.id);
    if (u.addresses.isEmpty) a.isDefault = true;
    if (a.isDefault) {
      for (final x in u.addresses) {
        x.isDefault = false;
      }
    }
    if (i >= 0) {
      u.addresses[i] = a;
    } else {
      u.addresses.add(a);
    }
    _save();
  }

  void deleteAddress(String id) {
    final u = current;
    if (u == null) return;
    final wasDefault = u.addresses.any((a) => a.id == id && a.isDefault);
    u.addresses.removeWhere((a) => a.id == id);
    if (wasDefault && u.addresses.isNotEmpty) u.addresses.first.isDefault = true;
    _save();
  }

  void setDefaultAddress(String id) {
    final u = current;
    if (u == null) return;
    for (final a in u.addresses) {
      a.isDefault = a.id == id;
    }
    _save();
  }

  // -------------------------------------------------------------- loyalty

  void _credit(AppUser u, int delta, PointsKind kind, String reason, {String? orderId, DateTime? at}) {
    if (delta == 0) return;
    u.points = (u.points + delta).clamp(0, 1 << 30);
    u.pointsLog.insert(0, PointsEntry(delta: delta, kind: kind, reason: reason, at: at ?? DateTime.now(), orderId: orderId));
    if (u.pointsLog.length > 200) u.pointsLog.removeRange(200, u.pointsLog.length);
  }

  /// System ledger entry (earn on delivery, redeem at checkout, refunds).
  /// [save] false lets batch callers persist once.
  void applyPoints(String userId, int delta, PointsKind kind, String reason, {String? orderId, DateTime? at, bool save = true}) {
    final u = userById(userId);
    if (u == null) return;
    _credit(u, delta, kind, reason, orderId: orderId, at: at);
    if (save) _save();
  }

  void flush() => _save();

  // -------------------------------------------------------------- admin

  void adjustPoints(String userId, int delta, String reason) {
    _requireAdmin();
    final u = userById(userId);
    if (u == null) return;
    _credit(u, delta, PointsKind.adjust, reason.isEmpty ? 'Adjusted by Simora' : reason);
    _save();
  }

  void _requireAdmin() {
    if (!isAdmin) throw StateError('Admin permission required');
  }

  void setBlocked(String userId, bool blocked) {
    _requireAdmin();
    final u = userById(userId);
    if (u == null || u.id == _currentId) return;
    u.blocked = blocked;
    _save();
  }

  void setRole(String userId, Role role) {
    _requireAdmin();
    final u = userById(userId);
    if (u == null || u.id == _currentId) return; // can't demote yourself
    u.role = role;
    _save();
  }

  void reset() {
    users = [];
    _currentId = null;
    _seed();
  }
}
