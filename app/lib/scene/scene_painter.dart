import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../models.dart';
import 'home_model.dart';
import 'light.dart';
import 'scene_state.dart';
import 'world.dart';

class ScenePainter extends CustomPainter {
  ScenePainter({
    required this.state,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.centreY,
  });

  final SceneState state;
  final double yaw, pitch, zoom;

  /// Where the middle of the home sits, as a share of the height.
  final double centreY;

  @override
  bool shouldRepaint(ScenePainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final model = HomeModel(state);
    final focal = math.max(size.height * 1.25, size.width * 1.15);
    final fit = math.min(size.width / 390, size.height / 420).clamp(0.6, 1.4);
    // Bigger homes push the camera back, but not all the way, so they still look bigger.
    final reach = state.type == HomeType.flat ? 27.0 : 9 + math.max(model.width, 7) * 0.92;
    final camera = Camera(
      target: V3(0, state.type == HomeType.flat ? 10.5 : 2.6, 0),
      yaw: yaw,
      pitch: pitch,
      distance: reach * 1.72 * zoom / math.sqrt(fit),
      centre: Offset(size.width / 2, size.height * centreY),
      focal: focal,
    );
    final n = state.night;

    _sky(canvas, size, camera, n);
    _hills(canvas, size, camera, n);
    _ground(canvas, size, camera, model, n);
    _distance(canvas, camera, model, n);
    _shadows(canvas, camera, model, n);
    // Once its work is done the crane swings away behind the home.
    final leaving = state.crane < 1 && model.load == null;
    if (state.crane > 0) _craneMast(canvas, camera, model, n);
    if (state.crane > 0 && leaving) _craneArm(canvas, camera, model, n);
    for (final solid in backToFront(model.solids, camera)) {
      drawSolid(canvas, solid, camera, n);
    }
    if (state.crane > 0 && !leaving) _craneArm(canvas, camera, model, n);
    if (state.pin > 0) _pin(canvas, camera);
    for (final dust in model.dust) {
      _dust(canvas, camera, dust);
    }
    _lamp(canvas, camera, model, n);
    if (state.garden > 0.5) _petals(canvas, camera, model, n);
  }

  // --- Sky ---

  void _sky(Canvas canvas, Size size, Camera camera, double n) {
    final horizon = camera.horizon;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, horizon),
          [
            skyMix(const Color(0xFF6FA6D2), const Color(0xFF6E6FA8), const Color(0xFF0B1030), n),
            skyMix(const Color(0xFFA9CDE4), const Color(0xFFE59A83), const Color(0xFF1C2350), n),
            skyMix(const Color(0xFFE4EEF0), const Color(0xFFFFD2A0), const Color(0xFF4A3F6E), n),
          ],
          const [0, 0.6, 1],
        ),
    );
    final stars = part(n, 0.65, 1);
    if (stars > 0) {
      for (var i = 0; i < 70; i++) {
        final twinkle = 0.55 + 0.45 * math.sin(state.time * (1 + noise(i + 0.3) * 2) + i);
        canvas.drawCircle(
          Offset(noise(i + 0.1) * size.width, noise(i + 0.2) * horizon * 0.8),
          0.5 + noise(i + 0.4),
          Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: stars * twinkle * 0.8),
        );
      }
    }
    // The sun goes down on the left while the moon comes up on the right.
    final sun = Offset(
      size.width * mix(0.46, 0.3, n),
      mix(horizon * 0.3, horizon * 1.15, math.min(1, n * 1.5)),
    );
    _glow(
      canvas,
      sun,
      size.shortestSide * mix(0.45, 0.8, math.min(1, n * 2)),
      skyMix(const Color(0xFFFFFBEA), const Color(0xFFFFC27A), const Color(0x00FF8A5C), n),
      0.75,
    );
    canvas.drawCircle(
      sun,
      17,
      Paint()
        ..color = skyMix(
          const Color(0xFFFFFDF2),
          const Color(0xFFFFE0A8),
          const Color(0x00FFE0A8),
          n,
        ),
    );
    if (stars > 0) {
      final moon = Offset(size.width * 0.8, mix(horizon * 0.7, horizon * 0.28, stars));
      _glow(canvas, moon, 70, const Color(0xFFCDD6FF), 0.35 * stars);
      canvas.drawCircle(
        moon,
        12,
        Paint()..color = const Color(0xFFF2F1E6).withValues(alpha: stars),
      );
      for (final (dx, dy, r) in const [(-3.0, -2.0, 2.4), (3.5, 3.0, 1.8), (1.0, -5.0, 1.3)]) {
        canvas.drawCircle(
          moon + Offset(dx, dy),
          r,
          Paint()..color = const Color(0xFFD6D3C4).withValues(alpha: stars),
        );
      }
    }
    _clouds(canvas, size, horizon, n);
    _birds(canvas, size, horizon, n);
  }

  void _glow(Canvas canvas, Offset at, double radius, Color colour, double strength) {
    canvas.drawCircle(
      at,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(at, radius, [
          colour.withValues(alpha: colour.a * strength),
          colour.withValues(alpha: 0),
        ]),
    );
  }

  void _clouds(Canvas canvas, Size size, double horizon, double n) {
    final colour = skyMix(
      const Color(0xFFFFFFFF),
      const Color(0xFFFFC9AE),
      const Color(0xFF3B4272),
      n,
    );
    for (var i = 0; i < 4; i++) {
      final wide = size.width * (0.3 + noise(i + 5.0) * 0.25);
      final span = size.width + wide * 2;
      final x = (noise(i + 1.0) * span + state.time * (3 + i * 1.5)) % span - wide;
      final y = horizon * (0.16 + noise(i + 9.0) * 0.42);
      // Flattened puffs, wide at the base and piled up in the middle.
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(1, 0.42);
      for (var j = 0; j < 12; j++) {
        final along = noise(i * 12 + j + 0.5) - 0.5;
        final pile = 1 - along.abs() * 1.7;
        final c = Offset(along * wide * 1.3, -noise(i * 12 + j + 0.9) * wide * 0.22 * pile);
        _glow(canvas, c, wide * (0.1 + 0.16 * pile), colour, 0.5);
      }
      canvas.restore();
    }
  }

  void _birds(Canvas canvas, Size size, double horizon, double n) {
    if (n > 0.6) return;
    final pen = Paint()
      ..color = const Color(0xFF2A3145).withValues(alpha: 0.55 * (1 - n / 0.6))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final lead = (state.time * 16) % (size.width * 2.4) - size.width * 0.5;
    for (var i = 0; i < 6; i++) {
      final at = Offset(
        lead - i * 13,
        horizon * 0.42 + (i.isEven ? i * 4.0 : -i * 3.0) + math.sin(state.time + i) * 3,
      );
      final flap = math.sin(state.time * 9 + i * 1.3) * 3;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx - 5, at.dy - flap)
          ..quadraticBezierTo(at.dx - 2, at.dy - 1.5, at.dx, at.dy)
          ..quadraticBezierTo(at.dx + 2, at.dy - 1.5, at.dx + 5, at.dy - flap),
        pen,
      );
    }
  }

  // --- The Margalla Hills, always to the north ---

  void _hills(Canvas canvas, Size size, Camera camera, double n) {
    final horizon = camera.horizon;
    double ridge(double a, double seed) =>
        0.55 +
        0.24 * math.sin(a * 2.1 + seed) +
        0.13 * math.sin(a * 5.3 + seed * 2.1) +
        0.06 * math.sin(a * 13 + seed * 3.7) +
        0.025 * math.sin(a * 31 + seed * 5.1);
    final haze = skyMix(
      const Color(0xFFBFD3DE),
      const Color(0xFFE7A98F),
      const Color(0xFF39396A),
      n,
    );
    final layers = [
      (
        0.135,
        1.3,
        Color.lerp(
          skyMix(const Color(0xFF6F8E9C), const Color(0xFF8C6E86), const Color(0xFF232A54), n),
          haze,
          0.45,
        )!,
      ),
      (
        0.105,
        4.1,
        Color.lerp(
          skyMix(const Color(0xFF5B7F74), const Color(0xFF74596B), const Color(0xFF1C2344), n),
          haze,
          0.22,
        )!,
      ),
      (
        0.07,
        7.7,
        skyMix(const Color(0xFF4A6E50), const Color(0xFF5C4B52), const Color(0xFF151B36), n),
      ),
    ];
    for (final (tall, seed, colour) in layers) {
      final path = Path()..moveTo(0, horizon + 2);
      for (double x = 0; x <= size.width + 4; x += 4) {
        final angle = yaw + math.atan((x - camera.centre.dx) / camera.focal);
        path.lineTo(x, horizon - ridge(angle * 1.7, seed) * tall * state.hills * camera.focal);
      }
      path
        ..lineTo(size.width + 4, horizon + 2)
        ..close();
      final top = horizon - tall * state.hills * camera.focal;
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, horizon + 1), [
            colour,
            Color.lerp(colour, haze, 0.55)!,
          ]),
      );
    }
  }

  // --- Ground, drive, footpath and road ---

  void _ground(Canvas canvas, Size size, Camera camera, HomeModel m, double n) {
    const up = V3(0, 1, 0);
    final horizon = camera.horizon;
    final near = lit(const Color(0xFF8A9E68), up, n), far = lit(const Color(0xFFA3B08E), up, n);
    canvas.drawRect(
      Rect.fromLTRB(0, horizon, size.width, size.height),
      Paint()..shader = ui.Gradient.linear(Offset(0, horizon), Offset(0, size.height), [far, near]),
    );
    void patch(double x0, double z0, double x1, double z1, Color colour) {
      final points = _clip([V3(x0, 0, z0), V3(x1, 0, z0), V3(x1, 0, z1), V3(x0, 0, z1)], camera);
      if (points.length < 3) return;
      canvas.drawPath(polygon(points.map(camera.project)), Paint()..color = lit(colour, up, n));
    }

    final w = m.width / 2, d = m.depth / 2;
    final kerb = d + 4.3;
    // The road, its kerb in the city's yellow and black, and the footpath.
    patch(-140, kerb, 140, kerb + 7.5, const Color(0xFF6C6F78));
    for (var x = -42.0; x < 42; x += 6) {
      patch(x, kerb + 3.6, x + 3, kerb + 3.8, const Color(0xFFE8E6DC));
    }
    patch(-140, d + 0.6, 140, d + 1.7, const Color(0xFFAFA99D));
    for (var i = -22; i < 22; i++) {
      patch(
        i * 1.5,
        kerb - 0.32,
        i * 1.5 + 1.5,
        kerb,
        i.isEven ? const Color(0xFFE9C53B) : const Color(0xFF33343A),
      );
    }
    // The plot: bare earth first, then a lawn once the garden goes in.
    final lawn = Color.lerp(
      const Color(0xFFAD8E68),
      const Color(0xFF6F9449),
      smooth(state.garden),
    )!;
    if (state.type == HomeType.flat) {
      patch(-w, -d, w, d + 0.6, const Color(0xFFB3ADA1));
    } else {
      patch(-w, -d, w, d, lawn);
      if (state.type == HomeType.farm) {
        final water = Color.lerp(
          const Color(0xFFAD8E68),
          const Color(0xFF3796B2),
          smooth(part(state.garden, 0.3, 1)),
        )!;
        patch(w * 0.24, d * 0.18, w * 0.86, d * 0.62, const Color(0xFFEDE7DA));
        patch(w * 0.29, d * 0.22, w * 0.81, d * 0.58, water);
        if (state.garden > 0.8 && n < 0.9) {
          final shine = Paint()
            ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.4 * (1 - n))
            ..strokeWidth = 1.2;
          for (var i = 0; i < 6; i++) {
            final z = d * mix(0.26, 0.54, i / 5),
                x = w * (0.36 + 0.3 * noise(i + 0.7)) + math.sin(state.time * 1.4 + i) * 0.5;
            canvas.drawLine(camera.project(V3(x, 0, z)), camera.project(V3(x + 1.1, 0, z)), shine);
          }
        }
      }
      final x = m.driveX, half = math.min(1.55, m.width * 0.17);
      patch(x - half, -d * 0.1, x + half, kerb - 0.32, const Color(0xFFBDB2A0));
      final joint = Paint()
        ..color = lit(const Color(0xFF9A8E78), up, n)
        ..strokeWidth = 0.8;
      for (var z = 0.0; z < kerb - 0.4; z += 1.1) {
        canvas.drawLine(
          camera.project(V3(x - half, 0, z)),
          camera.project(V3(x + half, 0, z)),
          joint,
        );
      }
    }
  }

  /// The rest of the city between here and the hills: trees and low houses fading into haze.
  void _distance(Canvas canvas, Camera camera, HomeModel m, double n) {
    final haze = skyMix(
      const Color(0xFFC9D8DC),
      const Color(0xFFE0AA94),
      const Color(0xFF34386A),
      n,
    );
    for (var i = 0; i < 120; i++) {
      // From far to near.
      final z = -m.depth / 2 - 12 - 170 * math.pow(1 - i / 120, 1.6).toDouble();
      final x = (noise(i + 0.15) - 0.5) * (110 - z * 1.7);
      final far = part(-z, 12, 190);
      final foot = V3(x, 0, z);
      if (camera.depth(foot) < 5) continue;
      final scale = camera.scaleAt(foot), at = camera.project(foot);
      if (noise(i + 0.35) > 0.6) {
        final w = 7 + noise(i + 0.5) * 5, h = 3.4 + (noise(i + 0.6) * 2.4).floor() * 2.2;
        final wall = Color.lerp(Mat.neighbour, noise(i + 0.7) > 0.6 ? Mat.brick : Mat.white, 0.35)!;
        final house = Solid(
          V3(x, 0, z - 6),
          V3(x + w, h, z),
          color: Color.lerp(wall, haze, far * 0.7)!,
          shadow: false,
        );
        drawSolid(canvas, house, camera, n);
        final glow = part(n, 0.5, 0.8);
        final pane = Paint()
          ..color = Color.lerp(
            lit(Color.lerp(const Color(0xFF6A8397), haze, far * 0.6)!, const V3(0, 0, 1), n),
            const Color(0xFFFFC765),
            noise(i + 0.9) > 0.3 ? glow * (1 - far * 0.4) : 0,
          )!;
        for (var row = 0; row < (h / 2.6).floor(); row++) {
          for (final u in const [0.2, 0.6]) {
            canvas.drawPath(
              polygon([
                camera.project(V3(x + w * u, 0.9 + row * 2.4, z)),
                camera.project(V3(x + w * (u + 0.2), 0.9 + row * 2.4, z)),
                camera.project(V3(x + w * (u + 0.2), 2.1 + row * 2.4, z)),
                camera.project(V3(x + w * u, 2.1 + row * 2.4, z)),
              ]),
              pane,
            );
          }
        }
      } else {
        final base = far > 0.12 && noise(i + 0.8) > 0.88
            ? const Color(0xFF8D7BC9)
            : const Color(0xFF4C7748);
        final colour = lit(Color.lerp(base, haze, far * 0.65)!, const V3(-0.3, 0.7, 0.6), n);
        final r = (1.7 + noise(i + 0.45) * 1.3) * scale;
        final paint = Paint()
          ..color = Color.lerp(colour, const Color(0xFF1B2438), 0.22 * (1 - far))!;
        canvas.drawOval(
          Rect.fromCenter(center: at - Offset(0, r * 0.9), width: r * 2.3, height: r * 2),
          paint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: at - Offset(r * 0.25, r * 1.25), width: r * 1.7, height: r * 1.4),
          paint..color = colour,
        );
      }
    }
    // Tufts of grass close by, so the ground does not look like paper.
    final blade = Paint()
      ..strokeWidth = 1
      ..color = lit(const Color(0xFF5F7A3D), const V3(0, 1, 0), n).withValues(alpha: 0.55);
    final w = m.width / 2, d = m.depth / 2;
    for (var i = 0; i < 240; i++) {
      final x = (noise(i + 0.11) - 0.5) * 60, z = mix(-20, d + 4, noise(i + 0.77));
      if (x.abs() < w + 0.3 && z < d + 0.3) continue;
      if (z > d + 0.5 && z < d + 1.8) continue;
      if ((x - m.driveX).abs() < 1.8 && z > d) continue;
      final p = V3(x, 0, z);
      if (camera.depth(p) < 3) continue;
      final at = camera.project(p), tall = 0.22 * camera.scaleAt(p);
      canvas.drawLine(at, at + Offset(tall * 0.35, -tall), blade);
      canvas.drawLine(at, at + Offset(-tall * 0.3, -tall * 0.8), blade);
    }
  }

  /// A street lamp that comes on at dusk and throws a pool of light on the road.
  void _lamp(Canvas canvas, Camera camera, HomeModel m, double n) {
    final foot = V3(-m.width / 2 - 0.9, 0, m.depth / 2 + 2.6);
    final pole = Paint()
      ..color = lit(const Color(0xFF666C78), const V3(0, 0, 1), n)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.2, 0.1 * camera.scaleAt(foot));
    final top = foot + const V3(0, 5.6, 0), head = foot + const V3(0.5, 5.9, 1.5);
    canvas.drawLine(camera.project(foot), camera.project(top), pole);
    canvas.drawLine(camera.project(top), camera.project(head), pole);
    final on = part(n, 0.45, 0.6);
    final at = camera.project(head), scale = camera.scaleAt(head);
    if (on > 0) {
      final pool = camera.project(V3(head.x, 0, head.z));
      canvas.save();
      canvas.translate(pool.dx, pool.dy);
      canvas.scale(1, math.sin(pitch).clamp(0.1, 1));
      canvas.drawCircle(
        Offset.zero,
        5 * scale,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(Offset.zero, 5 * scale, [
            const Color(0xFFFFC87A).withValues(alpha: 0.38 * on),
            const Color(0x00FFC87A),
          ]),
      );
      canvas.restore();
      _glow(canvas, at, 1.6 * scale, const Color(0xFFFFE0A3), 0.8 * on);
    }
    canvas.drawCircle(
      at,
      0.16 * scale,
      Paint()..color = Color.lerp(const Color(0xFFE8E8E2), const Color(0xFFFFF3CF), on)!,
    );
  }

  /// Cuts off the part of a shape that is behind the camera.
  List<V3> _clip(List<V3> points, Camera camera) {
    const near = 1.0;
    final out = <V3>[];
    for (var i = 0; i < points.length; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      final da = camera.depth(a) - near, db = camera.depth(b) - near;
      if (da >= 0) out.add(a);
      if ((da < 0) != (db < 0)) out.add(a + (b - a) * (da / (da - db)));
    }
    return out;
  }

  void _shadows(Canvas canvas, Camera camera, HomeModel m, double n) {
    // Where something touches the ground there is always a soft dark edge, day and night.
    final contact = Path();
    for (final s in m.solids) {
      if (!s.shadow || s.min.y > 0.1) continue;
      final r = s.paint == null ? 0.35 : -0.2;
      contact.addPath(
        polygon([
          for (final (x, z) in [
            (s.min.x - r, s.min.z - r),
            (s.max.x + r, s.min.z - r),
            (s.max.x + r, s.max.z + r),
            (s.min.x - r, s.max.z + r),
          ])
            camera.project(V3(x, 0, z)),
        ]),
        Offset.zero,
      );
    }
    canvas.drawPath(
      contact,
      Paint()
        ..color = const Color(0xFF1F2440).withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    final sun = sunDirection(n);
    final strength = 0.34 * (1 - part(n, 0.45, 0.85));
    if (strength <= 0.01) return;
    final reach = math.min(1 / sun.y, 3.2);
    final all = Path()..fillType = PathFillType.nonZero;
    for (final s in m.solids) {
      if (!s.shadow) continue;
      final round = s.paint != null;
      final points = <Offset>[];
      for (final y in [s.min.y, s.max.y]) {
        for (final x in [s.min.x, s.max.x]) {
          for (final z in [s.min.z, s.max.z]) {
            final inset = round ? 0.8 : 1.0;
            final px = mix(s.middle.x, x, inset), pz = mix(s.middle.z, z, inset);
            points.add(camera.project(V3(px - sun.x * y * reach, 0, pz - sun.z * y * reach)));
          }
        }
      }
      all.addPolygon(_hull(points), true);
    }
    canvas.drawPath(
      all,
      Paint()
        ..color = const Color(0xFF1F2440).withValues(alpha: strength)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
  }

  /// The outline around a set of points, always in the same direction so shadows merge.
  List<Offset> _hull(List<Offset> points) {
    points.sort((a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
    double turn(Offset o, Offset a, Offset b) =>
        (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
    List<Offset> half(Iterable<Offset> from) {
      final line = <Offset>[];
      for (final p in from) {
        while (line.length > 1 && turn(line[line.length - 2], line.last, p) <= 0) {
          line.removeLast();
        }
        line.add(p);
      }
      return line..removeLast();
    }

    return [...half(points), ...half(points.reversed)];
  }

  // --- The crane ---

  double get _mastX => state.type == HomeType.flat ? -10.5 : 0;
  double _mastHeight(HomeModel m) => (state.type == HomeType.flat ? 33 : 17) * state.crane;

  void _craneMast(Canvas canvas, Camera camera, HomeModel m, double n) {
    final z = -m.depth / 2 - 2, high = _mastHeight(m);
    const half = 0.5;
    final pen = _steel(camera, V3(_mastX, 0, z), n);
    for (final x in [-half, half]) {
      canvas.drawLine(
        camera.project(V3(_mastX + x, 0, z)),
        camera.project(V3(_mastX + x, high, z)),
        pen,
      );
    }
    pen.strokeWidth *= 0.55;
    for (double y = 0; y < high - 1; y += 1) {
      final flip = (y ~/ 1).isEven ? 1 : -1;
      canvas.drawLine(
        camera.project(V3(_mastX - half * flip, y, z)),
        camera.project(V3(_mastX + half * flip, y + 1, z)),
        pen,
      );
    }
  }

  Paint _steel(Camera camera, V3 at, double n) => Paint()
    ..color = lit(const Color(0xFFF2B91E), const V3(0, 0.3, 0.95), n)
    ..strokeCap = StrokeCap.round
    ..strokeWidth = math.max(1, 0.16 * camera.scaleAt(at));

  void _craneArm(Canvas canvas, Camera camera, HomeModel m, double n) {
    final high = _mastHeight(m);
    final foot = V3(_mastX, high, -m.depth / 2 - 2);
    final over = m.load ?? V3(1, 0, 0);
    // The arm points at the piece it is lowering, and drifts when it has nothing to do.
    final angle = m.load == null
        ? mix(2.6, 0.5, state.crane) + math.sin(state.time * 0.5) * 0.25
        : math.atan2(over.x - foot.x, over.z - foot.z);
    final way = V3(math.sin(angle), 0, math.cos(angle));
    final length = math.max(m.depth + 4, 16.0);
    final pen = _steel(camera, foot, n);
    V3 on(double along, double up) => foot + way * along + V3(0, up, 0);
    canvas.drawLine(camera.project(on(-5, 0)), camera.project(on(length, 0)), pen);
    canvas.drawLine(camera.project(on(0, 0)), camera.project(on(0, 2.6)), pen);
    pen.strokeWidth *= 0.6;
    canvas.drawLine(camera.project(on(0, 0.9)), camera.project(on(length, 0.3)), pen);
    canvas.drawLine(camera.project(on(0, 2.6)), camera.project(on(length * 0.8, 0.4)), pen);
    canvas.drawLine(camera.project(on(0, 2.6)), camera.project(on(-4.6, 0)), pen);
    for (double a = 0; a < length - 1; a += 1.2) {
      canvas.drawLine(
        camera.project(on(a, 0)),
        camera.project(on(a + 0.6, 0.8 - 0.5 * a / length)),
        pen,
      );
      canvas.drawLine(
        camera.project(on(a + 0.6, 0.8 - 0.5 * a / length)),
        camera.project(on(a + 1.2, 0)),
        pen,
      );
    }
    // Counterweight.
    final weight = on(-4.6, -0.5);
    final r = 0.75 * camera.scaleAt(weight);
    canvas.drawRect(
      Rect.fromCenter(center: camera.project(weight), width: r * 1.5, height: r * 1.3),
      Paint()..color = lit(const Color(0xFF7D7F86), const V3(0, 0, 1), n),
    );
    // Trolley, cable and sling.
    final along = m.load == null
        ? length * 0.6
        : math.sqrt(math.pow(over.x - foot.x, 2) + math.pow(over.z - foot.z, 2)).toDouble();
    final trolley = on(along, 0);
    final hook = m.load == null ? trolley + const V3(0, -3, 0) : over + const V3(0, 1.8, 0);
    final cable = Paint()
      ..color = const Color(0xFF2B2E36)
      ..strokeWidth = 1.2;
    canvas.drawLine(camera.project(trolley), camera.project(hook), cable);
    canvas.drawCircle(
      camera.project(hook),
      math.max(2, 0.16 * camera.scaleAt(hook)),
      Paint()..color = const Color(0xFFD23B2A),
    );
    if (m.load != null) {
      for (final (dx, dz) in const [(-2.2, -1.6), (2.2, -1.6), (2.2, 1.6), (-2.2, 1.6)]) {
        canvas.drawLine(
          camera.project(hook),
          camera.project(over + V3(dx, 0, dz)),
          cable..strokeWidth = 0.9,
        );
      }
    }
  }

  // --- Small moments ---

  /// A map pin drops onto the plot, squashes a little and sends out a ring.
  void _pin(Canvas canvas, Camera camera) {
    final t = state.pin;
    final fall = t < 0.45 ? 1 - math.pow(t / 0.45, 2).toDouble() : 0.0;
    final bounce = t >= 0.45 ? math.sin(part(t, 0.45, 0.75) * math.pi) * 0.9 : 0.0;
    final ground = camera.project(const V3(0, 0, 0));
    final tip = camera.project(V3(0, fall * 14 + bounce, 0));
    final r = 1.5 * camera.scaleAt(const V3(0, 0, 0));
    final ring = part(t, 0.45, 0.95);
    if (ring > 0 && ring < 1) {
      canvas.drawOval(
        Rect.fromCenter(
          center: ground,
          width: r * 6 * ring,
          height: r * 6 * ring * math.sin(pitch),
        ),
        Paint()
          ..color = const Color(0xFF5B4B9A).withValues(alpha: 1 - ring)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: ground, width: r * (1.3 - fall * 0.8), height: r * 0.35),
      Paint()..color = const Color(0xFF1F2440).withValues(alpha: 0.3 * (1 - fall)),
    );
    final head = tip - Offset(0, r * 2.1);
    final body = Path()
      ..moveTo(tip.dx, tip.dy)
      ..quadraticBezierTo(head.dx - r * 1.15, head.dy + r * 0.8, head.dx - r, head.dy)
      ..arcToPoint(Offset(head.dx + r, head.dy), radius: Radius.circular(r))
      ..quadraticBezierTo(head.dx + r * 1.15, head.dy + r * 0.8, tip.dx, tip.dy);
    canvas.drawPath(body, Paint()..color = const Color(0xFF5B4B9A));
    canvas.drawCircle(head, r * 0.42, Paint()..color = const Color(0xFFF3F4F1));
  }

  void _dust(Canvas canvas, Camera camera, Dust d) {
    for (var i = 0; i < 16; i++) {
      final angle = i / 16 * math.pi * 2 + noise(i + 0.1);
      final out = d.width * 0.5 + d.age * (1.2 + noise(i + 0.6) * 1.8);
      final at =
          d.at +
          V3(
            math.cos(angle) * out,
            0.2 + d.age * noise(i + 0.8) * 1.3,
            math.sin(angle) * out * 0.7,
          );
      final r = (0.35 + d.age * 0.9) * (0.6 + noise(i + 0.3)) * camera.scaleAt(at);
      _glow(canvas, camera.project(at), r, const Color(0xFFE9DCC6), 0.75 * (1 - d.age));
    }
  }

  void _petals(Canvas canvas, Camera camera, HomeModel m, double n) {
    final show = part(state.garden, 0.5, 1);
    final colour = lit(const Color(0xFFB9A3F2), const V3(0, 0.7, 0.7), n * 0.7);
    for (var i = 0; i < 26; i++) {
      final life = (state.time * (0.09 + noise(i + 0.2) * 0.06) + noise(i + 0.4)) % 1;
      final tree = i.isEven ? m.width / 2 + 6.2 : -m.width / 2 - 3.4;
      final drift = math.sin(state.time * 1.3 + i) * 0.5 + life * 3;
      final at = V3(
        tree + (noise(i + 0.7) - 0.5) * 3 + drift,
        4.6 * (1 - life),
        m.depth / 2 + 2.3 + (noise(i + 0.9) - 0.5) * 3,
      );
      final c = camera.project(at), r = 0.09 * camera.scaleAt(at);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(state.time * 2 + i);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: r * 2,
          height: r * (0.6 + math.sin(state.time * 5 + i).abs()),
        ),
        Paint()
          ..color = colour.withValues(
            alpha: show * math.min(1, (1 - life) * 5) * math.min(1, life * 8),
          ),
      );
      canvas.restore();
    }
  }
}
