import 'dart:math' as math;
import 'dart:ui';

import 'world.dart';

/// Three-way blend: [day] at 0, [golden] at 0.5, [night] at 1.
Color skyMix(Color day, Color golden, Color night, double t) =>
    t < 0.5 ? Color.lerp(day, golden, t * 2)! : Color.lerp(golden, night, t * 2 - 1)!;

/// Towards the sun. It starts high over the left shoulder and sinks behind the hills.
V3 sunDirection(double night) => V3(
  mix(-0.5, -0.95, night),
  mix(0.85, 0.16, math.min(1, night * 1.6)),
  mix(0.5, 0.35, night),
).unit;

const _normals = {
  Side.front: V3(0, 0, 1),
  Side.back: V3(0, 0, -1),
  Side.left: V3(-1, 0, 0),
  Side.right: V3(1, 0, 0),
  Side.top: V3(0, 1, 0),
};

/// The colour of a surface facing [normal]: soft light from the sky plus direct sun.
Color lit(Color base, V3 normal, double night) {
  final ambient = skyMix(
    const Color(0xFFB4BAC4),
    const Color(0xFF9A8FA8),
    const Color(0xFF39436A),
    night,
  );
  final sun = skyMix(
    const Color(0xFFFFF4DF),
    const Color(0xFFFFB878),
    const Color(0xFF1A2038),
    night,
  );
  final direct = math.max(0.0, normal.dot(sunDirection(night)));
  final up = normal.y * 0.12;
  double channel(double b, double a, double s) =>
      (b * (a * (0.86 + up) + s * direct * 0.74)).clamp(0.0, 1.0);
  return Color.from(
    alpha: base.a,
    red: channel(base.r, ambient.r, sun.r),
    green: channel(base.g, ambient.g, sun.g),
    blue: channel(base.b, ambient.b, sun.b),
  );
}

Path polygon(Iterable<Offset> points) => Path()..addPolygon([...points], true);

/// One side of a box: finds screen positions for points measured in metres along the wall.
class Face {
  Face(this.solid, this.side, this.camera) {
    final a = solid.min, b = solid.max;
    final (from, along, rise) = switch (side) {
      Side.front => (V3(a.x, a.y, b.z), const V3(1, 0, 0), V3(0, solid.stretch, 0)),
      Side.back => (V3(b.x, a.y, a.z), const V3(-1, 0, 0), V3(0, solid.stretch, 0)),
      Side.right => (V3(b.x, a.y, b.z), const V3(0, 0, -1), V3(0, solid.stretch, 0)),
      Side.left => (V3(a.x, a.y, a.z), const V3(0, 0, 1), V3(0, solid.stretch, 0)),
      Side.top => (V3(a.x, b.y, b.z), const V3(1, 0, 0), const V3(0, 0, -1)),
    };
    origin = from;
    across = along;
    up = rise;
  }

  final Solid solid;
  final Side side;
  final Camera camera;
  late final V3 origin, across, up;

  V3 get normal => _normals[side]!;
  double get width => side == Side.left || side == Side.right
      ? solid.max.z - solid.min.z
      : solid.max.x - solid.min.x;
  double get height =>
      side == Side.top ? solid.max.z - solid.min.z : (solid.max.y - solid.min.y) / solid.stretch;

  /// Only sides turned towards the camera are drawn.
  bool get visible => (camera.eye - origin).dot(normal) > 0;

  Offset at(double u, double v) => camera.project(origin + across * u + up * v);

  /// The screen shape of a rectangle on this wall. Rect.top is its lower edge, in metres.
  Path quad(Rect r) =>
      polygon([at(r.left, r.top), at(r.right, r.top), at(r.right, r.bottom), at(r.left, r.bottom)]);
}

final _fill = Paint()..isAntiAlias = true;

void drawSolid(Canvas canvas, Solid solid, Camera camera, double night) {
  if (solid.paint != null) {
    solid.paint!(canvas, camera);
    return;
  }
  for (final side in Side.values) {
    final face = Face(solid, side, camera);
    if (!face.visible) continue;
    final colour = lit(solid.color, face.normal, night);
    final whole = face.quad(Rect.fromLTRB(0, 0, face.width, face.height));
    if (side == Side.top) {
      canvas.drawPath(whole, _fill..color = colour);
      // Flat roofs have a raised edge, so the middle sits a little lower and darker.
      if (solid.shadow && face.width > 2 && face.height > 2) {
        canvas.drawPath(
          face.quad(Rect.fromLTRB(0, 0, face.width, face.height).deflate(0.28)),
          _fill..color = Color.lerp(colour, const Color(0xFF6B6458), 0.2)!,
        );
      }
    } else {
      // Walls are a little darker near the ground, where less of the sky reaches them.
      final low = face.at(face.width / 2, 0), high = face.at(face.width / 2, face.height);
      canvas.drawPath(
        whole,
        Paint()
          ..shader = Gradient.linear(low, high + const Offset(0, -0.01), [
            Color.lerp(colour, const Color(0xFF2A2740), 0.16)!,
            colour,
          ]),
      );
    }
    for (final decal in solid.decals) {
      if (decal.side == side) drawDecal(canvas, face, decal, night);
    }
  }
}

/// Every window has its own moment to light up as it gets dark, and a few stay dark.
double windowGlow(double seed, double night) => noise(seed) < 0.12
    ? 0
    : smooth(part(night, 0.42 + noise(seed + 0.5) * 0.4, 0.5 + noise(seed + 0.5) * 0.4));

void drawDecal(Canvas canvas, Face face, Decal d, double night) {
  if (d.show <= 0.01) return;
  // Clip to the part of the wall that has been built so far.
  final rect = Rect.fromLTRB(
    d.rect.left,
    d.rect.top,
    d.rect.right,
    math.min(d.rect.bottom, face.height),
  );
  if (rect.height <= 0.02 || rect.width <= 0.02) return;
  final r = d.show == 1
      ? rect
      : Rect.fromCenter(
          center: rect.center,
          width: rect.width * d.show,
          height: rect.height * d.show,
        );

  switch (d.kind) {
    case DecalKind.window || DecalKind.smallWindow:
      final small = d.kind == DecalKind.smallWindow;
      final frame = lit(
        small ? const Color(0xFFEFEBE2) : const Color(0xFF33363F),
        face.normal,
        night,
      );
      final edge = small ? 0.06 : 0.07;
      canvas.drawPath(face.quad(r.inflate(edge)), _fill..color = frame);
      final glow = windowGlow(d.seed, night);
      // By day the glass mirrors the sky: pale at the top, deep lower down.
      final sky = skyMix(
        const Color(0xFFBBD6EA),
        const Color(0xFFF2B98C),
        const Color(0xFF1B2340),
        night,
      );
      final deep = skyMix(
        const Color(0xFF4E7391),
        const Color(0xFF7A5A6E),
        const Color(0xFF10152B),
        night,
      );
      const warmTop = Color(0xFFFFD58A), warmLow = Color(0xFFFFB24D);
      final frosted = small ? const Color(0xFFE4EEF2) : sky;
      canvas.drawPath(
        face.quad(r),
        Paint()
          ..shader = Gradient.linear(face.at(r.center.dx, r.bottom), face.at(r.center.dx, r.top), [
            Color.lerp(frosted, warmTop, glow)!,
            Color.lerp(small ? sky : deep, warmLow, glow)!,
          ]),
      );
      if (!small) {
        // A slanted reflection, then the bars that divide the panes.
        canvas.drawPath(
          polygon([
            face.at(mix(r.left, r.right, 0.12), r.bottom),
            face.at(mix(r.left, r.right, 0.42), r.bottom),
            face.at(mix(r.left, r.right, 0.2), r.top),
            face.at(r.left, r.top),
            face.at(r.left, mix(r.top, r.bottom, 0.5)),
          ]),
          _fill
            ..color = const Color(
              0xFFFFFFFF,
            ).withValues(alpha: 0.2 * (1 - glow) * (1 - night * 0.8)),
        );
        final bar = Paint()
          ..color = frame
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.6, 0.06 * face.camera.scaleAt(face.origin));
        final panes = math.max(2, (r.width / 1.0).round());
        for (var i = 1; i < panes; i++) {
          final u = mix(r.left, r.right, i / panes);
          canvas.drawLine(face.at(u, r.top), face.at(u, r.bottom), bar);
        }
      }
      if (glow > 0) {
        final c = face.at(r.center.dx, r.center.dy);
        final size = r.height * face.camera.scaleAt(face.origin);
        canvas.drawCircle(
          c,
          size * 1.5,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = Gradient.radial(c, size * 1.5, [
              const Color(0xFFFFA63D).withValues(alpha: 0.2 * glow),
              const Color(0x00FFA63D),
            ]),
        );
      }

    case DecalKind.door:
      canvas.drawPath(
        face.quad(r.inflate(0.1)),
        _fill..color = lit(const Color(0xFFF7F3EA), face.normal, night),
      );
      canvas.drawPath(
        face.quad(r),
        _fill..color = lit(const Color(0xFF7A4527), face.normal, night),
      );
      final groove = Paint()
        ..color = lit(const Color(0xFF542C17), face.normal, night)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (final u in [0.25, 0.5, 0.75]) {
        canvas.drawLine(
          face.at(mix(r.left, r.right, u), r.top),
          face.at(mix(r.left, r.right, u), r.bottom),
          groove,
        );
      }

    case DecalKind.gate:
      final bar = Paint()
        ..color = lit(const Color(0xFF5A5F6C), face.normal, night)
        ..strokeWidth = math.max(0.7, 0.05 * face.camera.scaleAt(face.origin));
      for (var u = 0.18; u < rect.width; u += 0.24) {
        canvas.drawLine(
          face.at(rect.left + u, 0.12),
          face.at(rect.left + u, rect.bottom - 0.1),
          bar,
        );
      }
      canvas.drawLine(face.at(rect.left, 0.8), face.at(rect.right, 0.8), bar);

    case DecalKind.brick:
      canvas.drawPath(
        face.quad(rect),
        _fill..color = lit(const Color(0xFFB4593F), face.normal, night),
      );
      final mortar = Paint()
        ..color = lit(const Color(0xFFD9A58F), face.normal, night).withValues(alpha: 0.55)
        ..strokeWidth = math.max(0.35, 0.02 * face.camera.scaleAt(face.origin));
      var odd = false;
      for (var v = rect.top; v < rect.bottom; v += 0.22, odd = !odd) {
        canvas.drawLine(face.at(rect.left, v), face.at(rect.right, v), mortar);
        final high = math.min(v + 0.22, rect.bottom);
        for (var u = rect.left + (odd ? 0.25 : 0.5); u < rect.right; u += 0.5) {
          canvas.drawLine(face.at(u, v), face.at(u, high), mortar);
        }
      }

    case DecalKind.inset || DecalKind.stripe:
      canvas.drawPath(
        face.quad(r),
        _fill..color = lit(const Color(0xFFB79B7A), face.normal, night),
      );
  }
}
