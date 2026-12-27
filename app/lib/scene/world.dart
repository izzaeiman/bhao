/// A tiny 3D engine: points, a camera, and boxes drawn from back to front.
library;

import 'dart:math' as math;
import 'dart:ui';

/// A point in metres. x goes right, y goes up, z comes towards the street.
class V3 {
  const V3(this.x, this.y, this.z);
  final double x, y, z;

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double s) => V3(x * s, y * s, z * s);
  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 get unit => this * (1 / math.sqrt(dot(this)));
}

class Camera {
  Camera({
    required this.target,
    required this.yaw,
    required this.pitch,
    required this.distance,
    required this.centre,
    required this.focal,
  }) : _sinYaw = math.sin(yaw),
       _cosYaw = math.cos(yaw),
       _sinPitch = math.sin(pitch),
       _cosPitch = math.cos(pitch) {
    eye = target + V3(_sinYaw * _cosPitch, _sinPitch, _cosYaw * _cosPitch) * distance;
  }

  final V3 target;
  final double yaw, pitch, distance, focal;

  /// Where [target] lands on the screen.
  final Offset centre;
  final double _sinYaw, _cosYaw, _sinPitch, _cosPitch;
  late final V3 eye;

  /// How far in front of the camera a point is.
  double depth(V3 p) {
    final d = eye - p;
    return d.x * _sinYaw * _cosPitch + d.y * _sinPitch + d.z * _cosYaw * _cosPitch;
  }

  Offset project(V3 p) {
    final d = p - eye;
    final right = d.x * _cosYaw - d.z * _sinYaw;
    final up = -d.x * _sinYaw * _sinPitch + d.y * _cosPitch - d.z * _cosYaw * _sinPitch;
    final scale = focal / math.max(depth(p), 0.5);
    return centre + Offset(right * scale, -up * scale);
  }

  /// Pixels per metre at a point.
  double scaleAt(V3 p) => focal / math.max(depth(p), 0.5);

  /// The screen height of the horizon.
  double get horizon => centre.dy - focal * math.tan(pitch);
}

enum Side { front, back, left, right, top }

/// Something flat on a wall: a window, a door, a gate. Measured from the wall's lower left corner.
class Decal {
  const Decal(this.side, this.rect, this.kind, {this.seed = 0, this.show = 1});
  final Side side;

  /// left, bottom, right and top edges, in metres.
  final Rect rect;
  final DecalKind kind;
  final double seed;

  /// 0 is not there yet, 1 is fully open. Goes slightly past 1 while it springs open.
  final double show;
}

enum DecalKind { window, smallWindow, door, gate, brick, inset, stripe }

/// Anything that takes up a box of space. Boxes must not overlap, or the order cannot be right.
class Solid {
  Solid(
    this.min,
    this.max, {
    required this.color,
    this.decals = const [],
    this.stretch = 1,
    this.shadow = true,
    this.paint,
  });
  final V3 min, max;
  final Color color;
  final List<Decal> decals;

  /// Squashes the decals along with a home that is rising out of the ground.
  final double stretch;
  final bool shadow;

  /// Draws something that is not a box, such as a tree, inside this space.
  final void Function(Canvas canvas, Camera camera)? paint;

  V3 get middle => (min + max) * 0.5;
}

/// True if [a] can cover [b] on the screen: some flat plane between them has [a] on the eye's side.
bool _nearer(Solid a, Solid b, V3 eye) {
  const e = 0.001;
  bool axis(double aMin, double aMax, double bMin, double bMax, double eye) =>
      (aMax <= bMin + e && eye < bMin) || (aMin >= bMax - e && eye > bMax);
  return axis(a.min.x, a.max.x, b.min.x, b.max.x, eye.x) ||
      axis(a.min.y, a.max.y, b.min.y, b.max.y, eye.y) ||
      axis(a.min.z, a.max.z, b.min.z, b.max.z, eye.z);
}

/// Sorts solids so that each one is drawn before anything that can cover it.
List<Solid> backToFront(List<Solid> solids, Camera camera) {
  final start = [...solids]
    ..sort((a, b) => camera.depth(b.middle).compareTo(camera.depth(a.middle)));
  final n = start.length;
  final behind = List.generate(n, (_) => <int>[]);
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      final iNearer = _nearer(start[i], start[j], camera.eye);
      final jNearer = _nearer(start[j], start[i], camera.eye);
      if (iNearer && !jNearer) behind[i].add(j);
      if (jNearer && !iNearer) behind[j].add(i);
    }
  }
  final order = <Solid>[];
  final state = List.filled(n, 0);
  void visit(int i) {
    if (state[i] != 0) return;
    state[i] = 1;
    behind[i].forEach(visit);
    order.add(start[i]);
  }

  for (var i = 0; i < n; i++) {
    visit(i);
  }
  return order;
}

double mix(double a, double b, double t) => a + (b - a) * t;

/// How far [t] has got between [from] and [to], from 0 to 1.
double part(double t, double from, double to) => ((t - from) / (to - from)).clamp(0.0, 1.0);

double smooth(double t) => t * t * (3 - 2 * t);

/// Goes past 1 and settles back, like something that has just been pushed into place.
double springy(double t) => t <= 0
    ? 0
    : t >= 1
    ? 1
    : 1 - math.exp(-5.5 * t) * math.cos(9 * t) * (1 - t);

/// Repeatable "random" numbers from 0 to 1.
double noise(double seed) {
  final s = math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return s - s.floorToDouble();
}
