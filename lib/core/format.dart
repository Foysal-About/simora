import 'dart:math';

import 'package:intl/intl.dart';

final _money = NumberFormat.decimalPattern('en_IN');

/// Formats an amount in Bangladeshi Taka, e.g. ৳1,24,999.
String money(num v) => '৳${_money.format(v.round())}';

String dateShort(DateTime d) => DateFormat('d MMM yyyy').format(d);
String dateTime(DateTime d) => DateFormat('d MMM, h:mm a').format(d);
String timeOnly(DateTime d) => DateFormat('h:mm a').format(d);

String ago(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return dateShort(d);
}

String durationLabel(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds}s';
  if (d.inMinutes < 60) return '${d.inMinutes}m ${d.inSeconds % 60 == 0 ? '' : '${d.inSeconds % 60}s'}'.trim();
  if (d.inHours < 24) return '${d.inHours}h ${d.inMinutes % 60 == 0 ? '' : '${d.inMinutes % 60}m'}'.trim();
  return '${d.inDays}d ${d.inHours % 24 == 0 ? '' : '${d.inHours % 24}h'}'.trim();
}

final _rng = Random.secure();
const _alnum = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String randomCode(int len, {String chars = _alnum}) =>
    List.generate(len, (_) => chars[_rng.nextInt(chars.length)]).join();

String randomDigits(int len) => randomCode(len, chars: '0123456789');

/// Unique-enough local id with a readable prefix.
String newId(String prefix) => '$prefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${randomCode(3)}';
