import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';

/// Stylized, fully offline delivery map. The city layout is generated from the
/// order id (same order = same map); the rider position is derived from the
/// order status and how far the current step's timer has run.
class DeliveryMap extends StatefulWidget {
  final Order order;
  const DeliveryMap({super.key, required this.order});

  @override
  State<DeliveryMap> createState() => _DeliveryMapState();
}

class _DeliveryMapState extends State<DeliveryMap> with SingleTickerProviderStateMixin {
  // Drives the pulse; the rider position is read from the clock on each frame.
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
  late _Geo _geo = _Geo(widget.order.id);

  @override
  void didUpdateWidget(DeliveryMap old) {
    super.didUpdateWidget(old);
    if (old.order.id != widget.order.id) _geo = _Geo(widget.order.id);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrdersController>();
    final o = widget.order;
    final width = MediaQuery.sizeOf(context).width - Gap.lg * 2;
    final height = (width * .56).clamp(180.0, 260.0);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final faded = o.status.index >= OrderStatus.cancelled.index; // cancelled / returns / refund
    final palette = _Palette(
      land: context.colors.subtle,
      road: dark ? context.colors.border : Colors.white,
      block: dark ? const Color(0xFF151518) : const Color(0xFFE9E9EC),
      park: context.colors.success.withValues(alpha: dark ? .22 : .18),
      water: context.colors.info.withValues(alpha: dark ? .25 : .18),
      route: context.scheme.onSurface,
      muted: context.colors.muted,
      surface: context.scheme.surface,
      rider: statusColor(context, o.status),
      text: context.scheme.onSurface,
    );

    final eta = switch (o.status) {
      OrderStatus.delivered => 'Delivered',
      OrderStatus.deliveryFailed => 'Re-attempt pending',
      _ when faded => o.status.label,
      _ => 'ETA ${timeOnly(orders.eta(o))}',
    };

    return ClipRRect(
      borderRadius: BorderRadius.circular(Gap.radius),
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border.all(color: context.colors.border), borderRadius: BorderRadius.circular(Gap.radius)),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(children: [
            // Static city layer: repaints only when the order or theme changes.
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(isComplex: true, painter: _CityPainter(_geo, palette, faded: faded)),
              ),
            ),
            // Dynamic layer: route progress, rider and pulse.
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _RoutePainter(
                    geo: _geo,
                    palette: palette,
                    anim: _anim,
                    progress: () => _progress(o, orders),
                    status: o.status,
                    hubLabel: o.courier.hub,
                    faded: faded,
                  ),
                ),
              ),
            ),
            Positioned(
              left: Gap.sm,
              top: Gap.sm,
              child: Pill('Simulated map', color: context.colors.info, solid: true, icon: LucideIcons.flaskConical),
            ),
            Positioned(
              right: Gap.sm,
              top: Gap.sm,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: context.scheme.surface,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: context.colors.border),
                ),
                child: Text(eta, style: context.text.labelSmall?.copyWith(fontWeight: FontWeight.w600)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 0..1 along the whole route (warehouse → hub is 0..0.5, hub → you is 0.5..1).
double _progress(Order o, OrdersController orders) {
  final c = orders.config;
  // Freeze the clock while automation is paused.
  final now = o.paused ? (o.pausedAt ?? DateTime.now()) : (c.paused ? (c.pausedAt ?? DateTime.now()) : DateTime.now());
  final step = c.intervalFor(o.status).inMilliseconds;
  final f = step <= 0 ? 1.0 : (now.difference(o.stepStartedAt).inMilliseconds / step).clamp(0.0, 1.0);
  return switch (o.status) {
    OrderStatus.placed || OrderStatus.confirmed || OrderStatus.processing || OrderStatus.packed => 0,
    OrderStatus.shipped => .5 * f,
    OrderStatus.inTransit => .5 + .1 * f, // at the hub, leaving
    OrderStatus.outForDelivery => .6 + .4 * f,
    OrderStatus.deliveryFailed => .92,
    OrderStatus.cancelled => 0,
    _ => 1, // delivered, returns, refund
  };
}

class _Palette {
  final Color land, road, block, park, water, route, muted, surface, rider, text;
  const _Palette({
    required this.land,
    required this.road,
    required this.block,
    required this.park,
    required this.water,
    required this.route,
    required this.muted,
    required this.surface,
    required this.rider,
    required this.text,
  });

  @override
  bool operator ==(Object other) => other is _Palette && other.land == land && other.rider == rider && other.route == route;

  @override
  int get hashCode => Object.hash(land, rider, route);
}

/// City geometry in unit space (0..1), deterministic per order.
class _Geo {
  final List<double> xs = [], ys = [];
  late final Offset warehouse, hub, home;
  late final List<Offset> route; // polyline through the grid
  late final Rect park;
  late final double riverY;
  late final List<double> _segLen;

  _Geo(String seed) {
    var h = 0x811c9dc5;
    for (final u in seed.codeUnits) {
      h = ((h ^ u) * 0x01000193) & 0xffffffff;
    }
    final r = Random(h);
    for (var i = 0; i < 6; i++) {
      xs.add(.08 + i * .168 + (r.nextDouble() - .5) * .05);
    }
    for (var i = 0; i < 4; i++) {
      ys.add(.16 + i * .24 + (r.nextDouble() - .5) * .05);
    }
    warehouse = Offset(xs[0], ys[2 + r.nextInt(2)]);
    final hx = xs[2 + r.nextInt(2)];
    hub = Offset(hx, ys[r.nextInt(2)]);
    home = Offset(xs[5], ys[2 + r.nextInt(2)]);
    route = [warehouse, Offset(hub.dx, warehouse.dy), hub, Offset(hub.dx, home.dy), home];
    final pc = 1 + r.nextInt(3);
    park = Rect.fromLTRB(xs[pc] + .015, ys[0] - .14, xs[pc + 1] - .015, ys[0] - .015);
    riverY = (ys[1] + ys[2]) / 2 + (r.nextDouble() - .5) * .03;
    _segLen = [for (var i = 0; i < route.length - 1; i++) (route[i + 1] - route[i]).distance];
  }

  /// Fraction of the polyline covered when the rider is at [legT] (0..1 over both legs).
  /// Leg 1 (warehouse → hub) is the first two segments, leg 2 the last two.
  double _distanceAt(double legT) {
    final leg1 = _segLen[0] + _segLen[1];
    final leg2 = _segLen[2] + _segLen[3];
    return legT <= .5 ? leg1 * (legT / .5) : leg1 + leg2 * ((legT - .5) / .5);
  }

  Offset pointAt(double legT) {
    var d = _distanceAt(legT.clamp(0, 1));
    for (var i = 0; i < _segLen.length; i++) {
      if (d <= _segLen[i] || i == _segLen.length - 1) {
        final t = _segLen[i] == 0 ? 0.0 : (d / _segLen[i]).clamp(0.0, 1.0);
        return Offset.lerp(route[i], route[i + 1], t)!;
      }
      d -= _segLen[i];
    }
    return home;
  }

  /// Polyline points from the start up to [legT].
  List<Offset> pathUntil(double legT) {
    var d = _distanceAt(legT.clamp(0, 1));
    final out = [route.first];
    for (var i = 0; i < _segLen.length; i++) {
      if (d >= _segLen[i]) {
        out.add(route[i + 1]);
        d -= _segLen[i];
      } else {
        out.add(Offset.lerp(route[i], route[i + 1], _segLen[i] == 0 ? 0 : d / _segLen[i])!);
        break;
      }
    }
    return out;
  }
}

Offset _s(Offset p, Size size) => Offset(p.dx * size.width, p.dy * size.height);

class _CityPainter extends CustomPainter {
  final _Geo geo;
  final _Palette c;
  final bool faded;
  _CityPainter(this.geo, this.c, {required this.faded});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = c.land);
    final w = size.width, h = size.height;

    // Building blocks between roads.
    final block = Paint()..color = c.block;
    final xs = [0.0, ...geo.xs, 1.0], ys = [0.0, ...geo.ys, 1.0];
    for (var i = 0; i < xs.length - 1; i++) {
      for (var j = 0; j < ys.length - 1; j++) {
        final r = Rect.fromLTRB(xs[i] * w + 7, ys[j] * h + 7, xs[i + 1] * w - 7, ys[j + 1] * h - 7);
        if (r.width > 6 && r.height > 6) canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), block);
      }
    }

    // Park.
    final park = Rect.fromLTRB(geo.park.left * w, max(4, geo.park.top * h), geo.park.right * w, geo.park.bottom * h);
    canvas.drawRRect(RRect.fromRectAndRadius(park, const Radius.circular(6)), Paint()..color = c.park);

    // River: a soft wave across the map.
    final river = Path()..moveTo(0, geo.riverY * h);
    for (var x = 0.0; x <= w; x += 8) {
      river.lineTo(x, geo.riverY * h + sin(x / w * pi * 2.2) * 10);
    }
    canvas.drawPath(
      river,
      Paint()
        ..color = c.water
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );

    // Roads: grid plus one diagonal avenue.
    final road = Paint()
      ..color = c.road
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    for (final x in geo.xs) {
      canvas.drawLine(Offset(x * w, 0), Offset(x * w, h), road);
    }
    for (final y in geo.ys) {
      canvas.drawLine(Offset(0, y * h), Offset(w, y * h), road);
    }
    canvas.drawLine(Offset(0, h * .95), Offset(w * .55, 0), road..strokeWidth = 8);

    // Full route, faint and dashed: the part still ahead.
    _dashed(canvas, [for (final p in geo.route) _s(p, size)], Paint()
      ..color = c.muted.withValues(alpha: faded ? .35 : .6)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round);
  }

  static void _dashed(Canvas canvas, List<Offset> pts, Paint p) {
    const dash = 7.0, gap = 6.0;
    var on = true;
    var left = dash;
    for (var i = 0; i < pts.length - 1; i++) {
      var a = pts[i];
      final b = pts[i + 1];
      var seg = (b - a).distance;
      if (seg == 0) continue;
      final dir = (b - a) / seg;
      while (seg > 0) {
        final step = min(left, seg);
        final next = a + dir * step;
        if (on) canvas.drawLine(a, next, p);
        a = next;
        seg -= step;
        left -= step;
        if (left <= 0) {
          on = !on;
          left = on ? dash : gap;
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CityPainter old) => old.geo != geo || old.c != c || old.faded != faded;
}

class _RoutePainter extends CustomPainter {
  final _Geo geo;
  final _Palette palette;
  final Animation<double> anim;
  final double Function() progress;
  final OrderStatus status;
  final String hubLabel;
  final bool faded;

  _RoutePainter({
    required this.geo,
    required this.palette,
    required this.anim,
    required this.progress,
    required this.status,
    required this.hubLabel,
    required this.faded,
  }) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress();
    final c = palette;

    // Travelled part of the route, solid.
    final done = geo.pathUntil(t).map((p) => _s(p, size)).toList();
    if (done.length > 1) {
      final path = Path()..addPolygon(done, false);
      canvas.drawPath(
        path,
        Paint()
          ..color = c.route.withValues(alpha: faded ? .35 : 1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    final wh = _s(geo.warehouse, size), hub = _s(geo.hub, size), home = _s(geo.home, size);
    final delivered = status == OrderStatus.delivered;

    // Destination pulse while the parcel is still coming.
    if (!faded && !delivered) {
      final v = anim.value;
      canvas.drawCircle(home, 10 + 16 * v, Paint()..color = c.rider.withValues(alpha: .28 * (1 - v)));
    }

    _marker(canvas, wh, LucideIcons.warehouse, c.surface, c.text, 'Warehouse', size);
    _marker(canvas, hub, LucideIcons.building2, c.surface, c.text, hubLabel, size);
    _marker(canvas, home, delivered ? LucideIcons.check : LucideIcons.house, delivered ? c.rider : c.surface,
        delivered ? Colors.white : c.text, 'You', size);

    if (faded || delivered) return;
    // Rider bubble.
    final pos = _s(geo.pointAt(t), size);
    canvas.drawCircle(pos + const Offset(0, 2), 15, Paint()..color = Colors.black.withValues(alpha: .18));
    canvas.drawCircle(pos, 15, Paint()..color = c.rider);
    canvas.drawCircle(
      pos,
      15,
      Paint()
        ..color = c.surface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    _icon(canvas, pos, LucideIcons.bike, Colors.white, 16);
  }

  void _marker(Canvas canvas, Offset p, IconData icon, Color fill, Color ink, String label, Size size) {
    canvas.drawCircle(p, 12, Paint()..color = fill);
    canvas.drawCircle(
      p,
      12,
      Paint()
        ..color = palette.route.withValues(alpha: .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    _icon(canvas, p, icon, ink, 13);

    final tp = TextPainter(
      text: TextSpan(text: label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: palette.text)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 110);
    // Label above the marker, kept inside the map.
    var at = Offset(p.dx - tp.width / 2 - 5, p.dy - 34);
    if (at.dy < 34) at = Offset(at.dx, p.dy + 16); // too close to the top chips: place below
    at = Offset(at.dx.clamp(2, size.width - tp.width - 12), at.dy.clamp(2, size.height - tp.height - 6));
    final bg = RRect.fromRectAndRadius(Rect.fromLTWH(at.dx, at.dy, tp.width + 10, tp.height + 4), const Radius.circular(6));
    canvas.drawRRect(bg, Paint()..color = palette.surface.withValues(alpha: .92));
    tp.paint(canvas, at + const Offset(5, 2));
  }

  static void _icon(Canvas canvas, Offset center, IconData icon, Color color, double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: color),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.status != status || old.palette != palette || old.geo != geo || old.faded != faded || old.hubLabel != hubLabel;
}
