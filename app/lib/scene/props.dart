/// Things in the scene that are not boxes.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'light.dart';
import 'world.dart';

void paintTank(Canvas canvas, Camera camera, V3 base, double r, double high, double night) {
  final bottom = camera.project(base), top = camera.project(base + V3(0, high * 0.82, 0));
  final lid = camera.project(base + V3(0, high, 0));
  final rx = r * camera.scaleAt(base), ry = rx * math.sin(camera.pitch).abs().clamp(0.12, 1.0);
  final colour = lit(const Color(0xFF3F77B8), const V3(0, 0, 1), night);
  final dark = Color.lerp(colour, const Color(0xFF101830), 0.45)!;
  final body = Path()
    ..moveTo(bottom.dx - rx, bottom.dy)
    ..arcTo(
      Rect.fromCenter(center: bottom, width: rx * 2, height: ry * 2),
      math.pi,
      -math.pi,
      false,
    )
    ..lineTo(top.dx + rx, top.dy)
    ..lineTo(top.dx - rx, top.dy)
    ..close();
  final paint = Paint()
    ..shader = Gradient.linear(
      Offset(bottom.dx - rx, 0),
      Offset(bottom.dx + rx, 0),
      [colour, Color.lerp(colour, const Color(0xFFFFFFFF), 0.35 * (1 - night))!, dark],
      [0, 0.3, 1],
    );
  canvas.drawPath(body, paint);
  final ridge = Paint()
    ..color = dark.withValues(alpha: 0.5)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;
  for (final t in [0.3, 0.6]) {
    final c = Offset.lerp(bottom, top, t)!;
    canvas.drawArc(
      Rect.fromCenter(center: c, width: rx * 2, height: ry * 2),
      0,
      math.pi,
      false,
      ridge,
    );
  }
  final dome = Path()
    ..moveTo(top.dx - rx, top.dy)
    ..quadraticBezierTo(top.dx - rx * 0.6, lid.dy, lid.dx, lid.dy)
    ..quadraticBezierTo(top.dx + rx * 0.6, lid.dy, top.dx + rx, top.dy)
    ..arcTo(Rect.fromCenter(center: top, width: rx * 2, height: ry * 2), 0, math.pi, false)
    ..close();
  canvas.drawPath(dome, paint);
}

void paintCar(
  Canvas canvas,
  Camera camera,
  double x,
  double z,
  double wide,
  double long,
  double night,
) {
  const white = Color(0xFFF4F4F2);
  final body = Solid(V3(x - wide, 0.28, z - long), V3(x + wide, 0.82, z + long), color: white);
  final cabin = Solid(
    V3(x - wide * 0.86, 0.82, z - long * 0.62),
    V3(x + wide * 0.86, 1.32, z + long * 0.42),
    color: const Color(0xFF27303D),
  );
  // Wheels turn as the car rolls.
  void wheel(double wx, double wz) {
    final c = camera.project(V3(wx, 0.3, wz));
    final r = 0.31 * camera.scaleAt(V3(wx, 0.3, wz));
    final squash = math.sin(camera.yaw).abs().clamp(0.25, 1.0);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(squash, 1);
    canvas.drawCircle(Offset.zero, r, Paint()..color = const Color(0xFF16181D));
    canvas.drawCircle(Offset.zero, r * 0.55, Paint()..color = const Color(0xFFAEB4BD));
    canvas.rotate(z / 0.31);
    canvas.drawLine(
      Offset(-r * 0.5, 0),
      Offset(r * 0.5, 0),
      Paint()
        ..color = const Color(0xFF4A4F59)
        ..strokeWidth = r * 0.16,
    );
    canvas.restore();
  }

  drawSolid(canvas, body, camera, night);
  final side = math.sin(camera.yaw) >= 0 ? x + wide : x - wide;
  wheel(side, z + long * 0.62);
  wheel(side, z - long * 0.62);
  drawSolid(canvas, cabin, camera, night);
  // The roof is painted like the body, and the lamps face the camera because it backs in.
  final roof = Solid(
    V3(x - wide * 0.84, 1.3, z - long * 0.56),
    V3(x + wide * 0.84, 1.37, z + long * 0.34),
    color: white,
  );
  drawSolid(canvas, roof, camera, night);
  for (final lamp in [-0.72, 0.72]) {
    final c = camera.project(V3(x + wide * lamp, 0.6, z + long));
    final r = 0.13 * camera.scaleAt(V3(x, 0.6, z));
    canvas.drawCircle(
      c,
      r,
      Paint()..color = Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFFFE9B0), night)!,
    );
    if (night > 0.4) {
      canvas.drawCircle(
        c,
        r * 7,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(c, r * 7, [
            const Color(0xFFFFE3A0).withValues(alpha: 0.4 * part(night, 0.4, 0.8)),
            const Color(0x00FFE3A0),
          ]),
      );
    }
  }
}

/// Leaves are clusters of round blobs. The ones facing the sun are lighter, and all of them sway.
void paintTree(
  Canvas canvas,
  Camera camera,
  V3 base,
  double size,
  double seed,
  bool jacaranda,
  double time,
  double night,
) {
  final sway = math.sin(time * 1.1 + seed) * 0.06 * size;
  final fork = base + V3(sway * 0.4, 2.1 * size, 0);
  final scale = camera.scaleAt(base);
  final bark = Paint()
    ..color = lit(const Color(0xFF6B4E3A), const V3(0, 0, 1), night)
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 0.24 * size * scale;
  canvas.drawLine(camera.project(base), camera.project(fork), bark);

  // Many small tufts. The low, inner ones are drawn first and dark; the sunny outer ones go on top.
  final tufts = <(V3, double, double)>[];
  final count = (24 + scale * 5).clamp(40, 240).toInt();
  final fine = math.sqrt(90 / count).clamp(0.62, 1.15);
  for (var i = 0; i < count; i++) {
    final angle = noise(seed + i * 1.7) * math.pi * 2;
    final up = noise(seed + i * 3.1);
    final dome = math.sqrt(math.max(0.05, 1 - math.pow((up - 0.3) / 0.75, 2)));
    final out = math.sqrt(noise(seed + i * 2.3)) * 1.45 * dome;
    final flutter = math.sin(time * 2.3 + i * 0.9 + seed) * 0.018;
    tufts.add((
      V3(
        base.x + (math.cos(angle) * out + sway * (1 + up) + flutter) * size,
        base.y + (2.3 + up * 2.3 + flutter) * size,
        base.z + math.sin(angle) * out * size,
      ),
      (0.2 + noise(seed + i * 4.9) * 0.24) * size * fine,
      up,
    ));
  }
  bark.strokeWidth = 0.1 * size * scale;
  for (final (at, _, _) in tufts.take(6)) {
    canvas.drawLine(camera.project(fork), camera.project(at), bark);
  }
  tufts.sort((a, b) => camera.depth(b.$1).compareTo(camera.depth(a.$1)));
  final dark = jacaranda ? const Color(0xFF4C3C8C) : const Color(0xFF274B2E);
  final light = jacaranda ? const Color(0xFF9F8CD8) : const Color(0xFF86AE58);
  final leaf = Paint();
  for (final (index, (at, r, up)) in tufts.indexed) {
    final c = camera.project(at), radius = r * camera.scaleAt(at);
    // Light falls from the upper left, so tufts on that side are brighter.
    final sunny = (up * 0.62 + (base.x - at.x) / size * 0.13 + 0.2 + noise(seed + index) * 0.16)
        .clamp(0.0, 1.0);
    final colour = lit(Color.lerp(dark, light, sunny)!, V3(-0.4, 0.75, 0.5).unit, night);
    canvas.drawCircle(
      c + Offset(radius * 0.16, radius * 0.2),
      radius,
      leaf..color = Color.lerp(colour, const Color(0xFF141B33), 0.28)!,
    );
    canvas.drawCircle(c, radius * 0.88, leaf..color = colour);
    // Single leaves around the edge break up the round outline.
    for (var k = 0; k < 4; k++) {
      final angle = noise(seed + index * 5.3 + k) * math.pi * 2;
      final shade = noise(seed + index * 2.9 + k);
      canvas.drawCircle(
        c + Offset(math.cos(angle), math.sin(angle)) * radius * (0.78 + shade * 0.3),
        radius * (0.14 + shade * 0.16),
        leaf..color = Color.lerp(colour, const Color(0xFFFFFFFF), shade * 0.16 * (1 - night))!,
      );
    }
  }
}

/// Four sloping sides that meet at a ridge, with lines for the rows of tiles.
void paintHipRoof(
  Canvas canvas,
  Camera camera,
  double x0,
  double y0,
  double z0,
  double x1,
  double y1,
  double z1,
  double night,
) {
  final inset = math.min((x1 - x0) / 2, (z1 - z0) / 2);
  final zm = (z0 + z1) / 2;
  final r0 = V3(x0 + inset, y1, zm), r1 = V3(x1 - inset, y1, zm);
  final a = V3(x0, y0, z1), b = V3(x1, y0, z1), c = V3(x1, y0, z0), d = V3(x0, y0, z0);
  final slope = y1 - y0;
  final sides = [
    ([a, b, r1, r0], V3(0, inset, slope).unit),
    ([b, c, r1, r1], V3(slope, inset, 0).unit),
    ([c, d, r0, r1], V3(0, inset, -slope).unit),
    ([d, a, r0, r0], V3(-slope, inset, 0).unit),
  ];
  for (final (corners, normal) in sides) {
    if ((camera.eye - corners[0]).dot(normal) <= 0) continue;
    final colour = lit(const Color(0xFFA9492F), normal, night);
    canvas.drawPath(polygon(corners.map(camera.project)), Paint()..color = colour);
    final row = Paint()
      ..color = Color.lerp(colour, const Color(0xFF3A120A), 0.35)!.withValues(alpha: 0.7)
      ..strokeWidth = 0.8;
    for (var t = 0.1; t < 1; t += 0.1) {
      canvas.drawLine(
        camera.project(corners[0] + (corners[3] - corners[0]) * t),
        camera.project(corners[1] + (corners[2] - corners[1]) * t),
        row,
      );
    }
  }
}
