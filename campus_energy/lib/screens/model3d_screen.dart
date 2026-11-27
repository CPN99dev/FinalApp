import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../state/app_state.dart';
import 'detail_screens.dart';

/// A simple 3D model: each room is a box, stacked by building and floor.
/// The box colour shows the energy used on the selected day. Drag sideways to rotate.
class Model3DScreen extends StatelessWidget {
  const Model3DScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final range = s.dataRange;
    final days = range.eachDay.toList();
    final rooms = s.rooms;
    final dailyByRoom = {for (final r in rooms) r.key: s.dailyForRoom(r.key)};
    double val(String key, DateTime d) => dailyByRoom[key]?[d] ?? 0;

    final values = <String, double>{};
    for (final r in rooms) {
      final a = val(r.key, s.modelDayA), b = val(r.key, s.modelDayB);
      values[r.key] = switch (s.modelMode) { 0 => a, 1 => b, _ => b - a };
    }
    final diffMode = s.modelMode == 2;
    final maxAbs = values.values.fold<double>(0, (m, v) => max(m, v.abs()));

    Color colorFor(double v) {
      if (maxAbs == 0) return Colors.grey.shade400;
      final t = (v.abs() / maxAbs).clamp(0.0, 1.0);
      if (diffMode) {
        return v >= 0
            ? Color.lerp(Colors.grey.shade200, Colors.red.shade600, t)!
            : Color.lerp(Colors.grey.shade200, Colors.blue.shade600, t)!;
      }
      return HSVColor.fromAHSV(1, 120 * (1 - t), 0.75, 0.9).toColor();
    }

    final boxes = _layout(rooms, values, colorFor);

    return Scaffold(
      appBar: AppBar(title: const Text('3D model by consumption')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Day A')),
              ButtonSegment(value: 1, label: Text('Day B')),
              ButtonSegment(value: 2, label: Text('B - A')),
            ],
            selected: {s.modelMode},
            onSelectionChanged: (v) => s.setModel(mode: v.first),
          ),
        ),
        _DaySlider(
          label: 'Day A',
          days: days,
          value: s.modelDayA,
          onChanged: (d) => s.setModel(dayA: d),
        ),
        _DaySlider(
          label: 'Day B',
          days: days,
          value: s.modelDayB,
          onChanged: (d) => s.setModel(dayB: d),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            final painter = _BuildingPainter(boxes, s.modelYaw);
            return GestureDetector(
              onHorizontalDragUpdate: (d) => s.setModel(yaw: s.modelYaw + d.delta.dx * 0.01),
              onTapUp: (d) {
                final key = painter.roomAt(d.localPosition, c.biggest);
                if (key == null) return;
                _showRoom(context, s, key, val(key, s.modelDayA), val(key, s.modelDayB));
              },
              child: CustomPaint(size: c.biggest, painter: painter),
            );
          }),
        ),
        _Legend(diffMode: diffMode, maxAbs: maxAbs),
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('Drag sideways to rotate · Tap a room to see its figures',
              style: TextStyle(fontSize: 12)),
        ),
      ]),
    );
  }

  void _showRoom(BuildContext context, AppState s, String key, double a, double b) {
    final r = RoomRef.parse(key);
    final diff = b - a;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Room ${r.label} · Floor ${r.floor}', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 12),
          Text('Day A (${fmtDay(s.modelDayA)}): ${fmtKwh(a)}'),
          Text('Day B (${fmtDay(s.modelDayB)}): ${fmtKwh(b)}'),
          Text(
            'Difference: ${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)} kWh'
            '${a == 0 ? ' (day A is 0, no %)' : ' (${diff >= 0 ? '+' : ''}${(diff / a * 100).toStringAsFixed(1)} %)'}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => RoomDetailScreen(roomKey: key)));
            },
            child: const Text('Open room detail'),
          ),
        ]),
      ),
    );
  }

  List<_Box> _layout(List<RoomRef> rooms, Map<String, double> values, Color Function(double) colorFor) {
    final byBuilding = <String, Map<int, List<RoomRef>>>{};
    for (final r in rooms) {
      byBuilding.putIfAbsent(r.building, () => {}).putIfAbsent(r.floor, () => []).add(r);
    }
    final boxes = <_Box>[];
    var bx = 0.0;
    for (final b in byBuilding.keys.toList()..sort()) {
      final floors = byBuilding[b]!;
      var width = 0;
      for (final f in floors.keys) {
        final list = floors[f]!..sort((x, y) => x.room.compareTo(y.room));
        width = max(width, list.length);
        for (var i = 0; i < list.length; i++) {
          final r = list[i];
          boxes.add(_Box(
            key: r.key,
            label: r.room,
            x: bx + i * 1.05,
            y: (f - 1) * 0.75,
            z: 0,
            w: 1,
            h: 0.7,
            d: 1.3,
            color: colorFor(values[r.key] ?? 0),
            building: b,
          ));
        }
      }
      bx += width * 1.05 + 0.9;
    }
    return boxes;
  }
}

class _Box {
  final String key, label, building;
  final double x, y, z, w, h, d;
  final Color color;
  const _Box({
    required this.key,
    required this.label,
    required this.building,
    required this.x,
    required this.y,
    required this.z,
    required this.w,
    required this.h,
    required this.d,
    required this.color,
  });
}

class _Face {
  final List<Offset> pts;
  final double depth;
  final Color color;
  final _Box box;
  final bool isFront;
  _Face(this.pts, this.depth, this.color, this.box, this.isFront);

  Path get path => Path()..addPolygon(pts, true);
}

class _BuildingPainter extends CustomPainter {
  final List<_Box> boxes;
  final double yaw;
  static const pitch = 0.55;
  _BuildingPainter(this.boxes, this.yaw);

  List<_Face> _faces(Size size) {
    if (boxes.isEmpty) return [];
    var minX = double.infinity, maxX = -double.infinity, maxY = 0.0, maxZ = 0.0;
    for (final b in boxes) {
      minX = min(minX, b.x);
      maxX = max(maxX, b.x + b.w);
      maxY = max(maxY, b.y + b.h);
      maxZ = max(maxZ, b.z + b.d);
    }
    final cx = (minX + maxX) / 2, cy = maxY / 2, cz = maxZ / 2;
    final cosY = cos(yaw), sinY = sin(yaw), cosP = cos(pitch), sinP = sin(pitch);

    // Project at scale 1, then scale so the model fits the canvas.
    (Offset, double) project(double x, double y, double z) {
      final dx = x - cx, dy = y - cy, dz = z - cz;
      final x1 = dx * cosY - dz * sinY;
      final z1 = dx * sinY + dz * cosY;
      final sy = -dy * cosP + z1 * sinP;
      final depth = z1 * cosP + dy * sinP;
      return (Offset(x1, sy), depth);
    }

    final faces = <_Face>[];
    for (final b in boxes) {
      final x0 = b.x, x1 = b.x + b.w, y0 = b.y, y1 = b.y + b.h, z0 = b.z, z1 = b.z + b.d;
      final quads = <(List<List<double>>, double, bool)>[
        ([[x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1]], 1.15, false), // top
        ([[x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]], 0.95, true), // front
        ([[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0]], 0.8, false), // sau
        ([[x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0]], 0.75, false), // left
        ([[x1, y0, z0], [x1, y0, z1], [x1, y1, z1], [x1, y1, z0]], 0.75, false), // right
      ];
      for (final (q, shade, front) in quads) {
        final pts = <Offset>[];
        var depth = 0.0;
        for (final v in q) {
          final (p, dep) = project(v[0], v[1], v[2]);
          pts.add(p);
          depth += dep / 4;
        }
        faces.add(_Face(pts, depth, _shade(b.color, shade), b, front));
      }
    }
    var lo = const Offset(double.infinity, double.infinity), hi = -lo;
    for (final f in faces) {
      for (final p in f.pts) {
        lo = Offset(min(lo.dx, p.dx), min(lo.dy, p.dy));
        hi = Offset(max(hi.dx, p.dx), max(hi.dy, p.dy));
      }
    }
    final bw = max(hi.dx - lo.dx, 1e-6), bh = max(hi.dy - lo.dy, 1e-6);
    final k = min(size.width * 0.92 / bw, (size.height - 30) * 0.92 / bh);
    final mid = (lo + hi) / 2;
    final target = Offset(size.width / 2, (size.height - 24) / 2);
    for (final f in faces) {
      for (var i = 0; i < f.pts.length; i++) {
        f.pts[i] = (f.pts[i] - mid) * k + target;
      }
    }
    faces.sort((a, b) => a.depth.compareTo(b.depth));
    return faces;
  }

  static Color _shade(Color c, double f) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness * f).clamp(0.0, 1.0)).toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final faces = _faces(size);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.black54;
    for (final f in faces) {
      canvas.drawPath(f.path, Paint()..color = f.color);
      canvas.drawPath(f.path, stroke);
      if (f.isFront) {
        final c = f.pts.reduce((a, b) => a + b) / 4;
        final area = (f.pts[1] - f.pts[0]).distance;
        if (area > 22) {
          final tp = TextPainter(
            text: TextSpan(text: f.box.label, style: const TextStyle(fontSize: 10, color: Colors.black87)),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
        }
      }
    }
    // Put each building label just below that building's lowest point.
    final bottom = <String, Offset>{};
    final sumX = <String, (double, int)>{};
    for (final f in faces) {
      for (final p in f.pts) {
        final b = f.box.building;
        if (bottom[b] == null || p.dy > bottom[b]!.dy) bottom[b] = p;
        final (s, n) = sumX[b] ?? (0.0, 0);
        sumX[b] = (s + p.dx, n + 1);
      }
    }
    for (final b in bottom.keys) {
      final (s, n) = sumX[b]!;
      final p = Offset(s / n, bottom[b]!.dy);
      final tp = TextPainter(
        text: TextSpan(
          text: 'Building $b',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p + Offset(-tp.width / 2, 6));
    }
  }

  String? roomAt(Offset pos, Size size) {
    final faces = _faces(size);
    for (final f in faces.reversed) {
      if (f.path.contains(pos)) return f.box.key;
    }
    return null;
  }

  @override
  bool shouldRepaint(_BuildingPainter old) => old.boxes != boxes || old.yaw != yaw;
}

class _DaySlider extends StatelessWidget {
  final String label;
  final List<DateTime> days;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  const _DaySlider({required this.label, required this.days, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    var idx = days.indexOf(dateOnly(value));
    if (idx < 0) idx = 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        SizedBox(width: 128, child: Text('$label: ${fmtDay(days[idx])}', style: const TextStyle(fontSize: 13))),
        Expanded(
          child: Slider(
            value: idx.toDouble(),
            min: 0,
            max: max(1, days.length - 1).toDouble(),
            divisions: max(1, days.length - 1),
            onChanged: (v) => onChanged(days[v.round().clamp(0, days.length - 1)]),
          ),
        ),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  final bool diffMode;
  final double maxAbs;
  const _Legend({required this.diffMode, required this.maxAbs});

  @override
  Widget build(BuildContext context) {
    final colors = diffMode
        ? [Colors.blue.shade600, Colors.grey.shade200, Colors.red.shade600]
        : [for (var i = 0; i <= 4; i++) HSVColor.fromAHSV(1, 120 * (1 - i / 4), 0.75, 0.9).toColor()];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(children: [
        Text(diffMode ? '-${maxAbs.toStringAsFixed(0)}' : '0', style: const TextStyle(fontSize: 11)),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 10,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              gradient: LinearGradient(colors: colors),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text('${diffMode ? '+' : ''}${maxAbs.toStringAsFixed(0)} kWh', style: const TextStyle(fontSize: 11)),
      ]),
    );
  }
}
