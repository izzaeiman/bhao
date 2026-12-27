import 'dart:math' as math;
import 'dart:ui';

import '../models.dart';
import 'props.dart';
import 'scene_state.dart';
import 'world.dart';

/// Materials seen on almost every street in the city.
abstract final class Mat {
  static const plaster = Color(0xFFF1EBDF);
  static const white = Color(0xFFFAF8F3);
  static const brick = Color(0xFFB4593F);
  static const stone = Color(0xFFBFA98A);
  static const roof = Color(0xFFD9D3C8);
  static const metal = Color(0xFF2B2E36);
  static const tile = Color(0xFFA9492F);
  static const tank = Color(0xFF3D6FA8);
  static const neighbour = Color(0xFFD9D5CC);
  static const highlight = Color(0xFF8E7CCB);
}

/// Where something heavy has just landed. [age] runs from 0 to 1 while the dust settles.
typedef Dust = ({V3 at, double width, double age});

/// Turns a [SceneState] into boxes.
class HomeModel {
  HomeModel(this.s) {
    final (w, d) = plotSizeOf(s.type, s.marla);
    width = w;
    depth = d;
    switch (s.type) {
      case HomeType.house:
        _house();
      case HomeType.flat:
        _flat();
      case HomeType.farm:
        _farm();
    }
    if (s.type != HomeType.flat) _boundary();
    _car();
    _trees();
    _neighbours();
  }

  final SceneState s;
  late final double width, depth;
  final solids = <Solid>[];
  final dust = <Dust>[];

  /// Top of the finished home, used to frame the camera.
  double height = 4;

  /// The piece hanging from the crane, if there is one.
  V3? load;

  // --- Building blocks ---

  void _box(
    double x0,
    double y0,
    double z0,
    double x1,
    double y1,
    double z1,
    Color color, {
    List<Decal> decals = const [],
    bool shadow = true,
  }) {
    if (x1 - x0 < 0.02 || (y1 - y0) * s.rise < 0.02 || z1 - z0 < 0.02) return;
    solids.add(
      Solid(
        V3(x0, y0 * s.rise, z0),
        V3(x1, y1 * s.rise, z1),
        color: color,
        decals: decals,
        stretch: s.rise,
        shadow: shadow,
      ),
    );
  }

  /// How high above its place a piece is while the crane lowers it. It eases down, touches, and
  /// settles with a small bounce.
  double _hoist(double t, {double from = 13}) {
    if (t >= 1) return 0;
    if (t < 0.86) return from * (1 - smooth(t / 0.86)) + 0.12;
    final u = (t - 0.86) / 0.14;
    return 0.22 * math.sin(u * math.pi) * (1 - u);
  }

  /// Marks a piece as hanging from the crane, and raises dust when it lands.
  void _track(double t, V3 top, double groundY, double size) {
    if (t > 0 && t < 0.92) load = top;
    if (t > 0.86 && t < 1) {
      dust.add((at: V3(top.x, groundY, top.z), width: size, age: (t - 0.86) / 0.14));
    }
  }

  /// Walls go up one course of bricks at a time.
  double _courses(double t, double full) {
    if (t >= 1) return full;
    const course = 0.22;
    final reached = full * t;
    final whole = (reached / course).floorToDouble() * course;
    return whole + course * smooth((reached - whole) / course);
  }

  double _pop(double count, int index) =>
      springy(part(s.windows * (count + 1.5), index.toDouble(), index + 1.6)) *
      part(count, index.toDouble(), index + 1);

  /// Bedroom windows, spread evenly along a wall.
  List<Decal> _windows(
    Side side,
    double wall, {
    required int count,
    required int first,
    required double bottom,
    double high = 1.55,
    double wide = 1.9,
  }) {
    final space = wall / count;
    final w = math.min(wide, space * 0.72);
    return [
      for (var i = 0; i < count; i++)
        Decal(
          side,
          Rect.fromLTRB(
            space * (i + 0.5) - w / 2,
            bottom,
            space * (i + 0.5) + w / 2,
            bottom + high,
          ),
          DecalKind.window,
          seed: first + i + 1.0,
          show: _pop(s.bedrooms, first + i),
        ),
    ];
  }

  /// One small frosted window per bathroom, down the side of the house.
  List<Decal> _bathWindows(double wall, int first, int count, double bottom) => [
    for (var i = 0; i < count; i++)
      Decal(
        Side.right,
        Rect.fromLTWH(wall * (i + 0.5) / count - 0.35, bottom, 0.7, 0.75),
        DecalKind.smallWindow,
        seed: 20.0 + first + i,
        show:
            springy(part(s.tank * (s.bathrooms + 1), (first + i).toDouble(), first + i + 1.4)) *
            part(s.bathrooms, (first + i).toDouble(), first + i + 1),
      ),
  ];

  // --- House: three bays, a brick stair tower, slabs that overhang, and a car porch ---

  void _house() {
    const storey = 3.2, slab = 0.26;
    final left = -width / 2 + 0.75, right = width / 2 - 0.75;
    final back = -depth / 2 + 0.8;
    final front = back + depth * 0.52;
    final w = right - left;
    final towerLeft = left + w * 0.36, towerRight = towerLeft + math.max(1.3, w * 0.15);
    final porch = front + math.min(4.6, depth * 0.27);

    final wall = _courses(s.walls, storey);
    final showing = s.windows > 0;
    if (s.walls > 0) {
      // The left bay is the entrance, set back under the porch.
      _box(
        left,
        0,
        back,
        towerLeft,
        wall,
        front - 0.6,
        Mat.plaster, //
        decals: [
          if (s.walls >= 1)
            Decal(
              Side.front,
              Rect.fromLTWH((towerLeft - left) * 0.5 - 0.6, 0, 1.2, 2.3),
              DecalKind.door,
              show: springy(part(s.roof, 0.6, 1)),
            ),
        ],
      );
      _box(
        towerRight,
        0,
        back,
        right,
        wall,
        front,
        Mat.plaster, //
        decals: [
          if (showing)
            ..._windows(
              Side.front,
              right - towerRight,
              count: 1,
              first: 0,
              bottom: 0.7,
              high: 1.9,
              wide: 3.2,
            ),
          ..._bathWindows(front - back, 0, 2, 1.9),
        ],
      );
      for (final x in [left + 0.02, towerLeft - 0.3]) {
        _box(x, 0, porch - 0.4, x + 0.26, _courses(s.walls, storey), porch - 0.14, Mat.white);
      }
    }

    // Slabs come in on the crane. The first one also covers the porch.
    if (s.roof > 0) {
      final up = _hoist(s.roof);
      final y = storey + up;
      _box(left - 0.25, y, front - 0.6, towerLeft, y + slab, porch, Mat.white);
      _box(left - 0.25, y, back - 0.15, towerLeft, y + slab, front - 0.6, Mat.white);
      _box(towerRight, y, back - 0.15, right + 0.25, y + slab, front + 0.35, Mat.white);
      _track(s.roof, V3((left + right) / 2, y + slab, (back + front) / 2), storey, w);
    }
    height = storey + slab;

    // Upper floors. The right bay leans out over the lawn, the left one leaves a terrace.
    var floor = storey + slab;
    var firstWindow = 1, firstBath = 2;
    final extra = s.storeys - 1;
    for (var level = 0; level < 2; level++) {
      final here = (extra - level).clamp(0.0, 1.0);
      if (here <= 0.01) break;
      final count = extra.ceil();
      final t = part(s.upper * count, level.toDouble(), level + 1.0) * here;
      final top = level == 0;
      final high = _courses(part(t, 0, 0.55), storey - 0.2) * here;
      final x0 = top ? left : left + w * 0.06, x1 = top ? right : right - w * 0.16;
      final z1 = top ? front + 0.3 : front - 1.7;
      if (high > 0.02) {
        final perWall = [2, 1];
        _box(
          towerRight,
          floor,
          back,
          x1,
          floor + high,
          z1,
          top ? Mat.white : Mat.plaster, //
          decals: [
            ..._windows(
              Side.front,
              x1 - towerRight,
              count: perWall[0],
              first: firstWindow,
              bottom: 0.65,
            ),
            ..._bathWindows(z1 - back, firstBath, 2, 1.5),
            if (level == 0)
              ..._windows(
                Side.right,
                z1 - back,
                count: 3,
                first: 7,
                bottom: 0.7,
                wide: 1.3,
              ).skip(1).take(1),
          ],
        );
        _box(
          x0,
          floor,
          back,
          towerLeft,
          floor + high,
          front - 1.9,
          Mat.stone, //
          decals: _windows(
            Side.front,
            towerLeft - x0,
            count: perWall[1],
            first: firstWindow + 2,
            bottom: 0.5,
            high: 1.9,
          ),
        );
        // Terrace railing.
        if (level == 0 && t >= 1) {
          _box(
            x0,
            floor,
            porch - 0.12,
            towerLeft - 0.05,
            floor + 0.85,
            porch - 0.06,
            const Color(0x8CB9D3DE),
            shadow: false,
          );
        }
      }
      final slabTime = part(t, 0.5, 1);
      if (slabTime > 0 && here > 0.5) {
        final up = _hoist(slabTime);
        final y = floor + high + up;
        _box(x0 - 0.2, y, back - 0.15, towerLeft, y + slab, front - 1.5, Mat.white);
        _box(towerRight, y, back - 0.15, x1 + 0.25, y + slab, z1 + 0.35, Mat.white);
        _track(slabTime, V3((x0 + x1) / 2, y + slab, (back + front) / 2), floor + high, w);
      }
      floor += (storey - 0.2) * here + slab * part(here, 0.4, 0.6);
      firstWindow += 3;
      firstBath += 2;
    }
    height = floor;

    // The stair tower climbs with the house and carries the water tank.
    final towerTop = s.walls < 1
        ? _courses(s.walls, storey)
        : storey + (floor - storey) * smooth(s.upper) + 1.5 * springy(part(s.tank, 0, 0.35));
    if (s.walls > 0) {
      _box(
        towerLeft,
        0,
        back + 0.3,
        towerRight,
        towerTop,
        front + 0.12,
        Mat.brick, //
        decals: [
          Decal(Side.front, Rect.fromLTRB(0, 0, towerRight - towerLeft, towerTop), DecalKind.brick),
          Decal(Side.right, Rect.fromLTRB(0, 0, front - back - 0.2, towerTop), DecalKind.brick),
          if (s.storeys > 1)
            Decal(
              Side.front,
              Rect.fromLTRB(
                (towerRight - towerLeft) * 0.3,
                storey,
                (towerRight - towerLeft) * 0.7,
                math.max(storey, floor - 0.6),
              ),
              DecalKind.window,
              seed: 11,
              show: smooth(part(s.windows, 0.3, 0.8)),
            ),
        ],
      );
    }
    height = math.max(height, towerTop);
    _tank(V3((towerLeft + towerRight) / 2, towerTop, back + (front - back) * 0.45));
  }

  /// The blue water tank on every Islamabad roof.
  void _tank(V3 at) {
    final t = part(s.tank, 0.3, 1);
    if (t <= 0) return;
    final r = 0.62, high = 1.35, base = at.y * s.rise + _hoist(t, from: 9);
    solids.add(
      Solid(
        V3(at.x - r, base, at.z - r),
        V3(at.x + r, base + high, at.z + r),
        color: Mat.tank,
        paint: (canvas, camera) =>
            paintTank(canvas, camera, V3(at.x, base, at.z), r, high, s.night),
      ),
    );
    _track(t, V3(at.x, base + high, at.z), at.y, 1.5);
    height = math.max(height, at.y + high);
  }

  // --- Flat: a tower where one home is picked out in jacaranda ---

  void _flat() {
    const floors = 8, storey = 3.0;
    final x0 = -7.5, x1 = 7.5, z0 = -6.0, z1 = 4.5;
    // The chosen flat gets wider with its size, up to the whole front.
    final wide = (3.2 + s.marla * 0.62).clamp(3.8, 13.5);
    const mine = 4;
    final built = s.walls >= 1 && s.roof >= 1
        ? floors.toDouble()
        : floors * (s.walls * 0.5 + s.roof * 0.5);
    for (var f = 0; f < floors; f++) {
      final t = part(built, f.toDouble(), f + 1.0);
      if (t <= 0) break;
      final up = _hoist(t, from: 11);
      final y = f * storey + up;
      final split = f == mine ? x1 - wide : x1;
      final wall = split - x0;
      List<Decal> glass(double wall, int row) => [
        for (var i = 0; i < (wall / 2.5).floor(); i++)
          Decal(
            Side.front,
            Rect.fromLTWH(wall * (i + 0.5) / (wall / 2.5).floor() - 0.8, 0.7, 1.6, 1.5),
            DecalKind.window,
            seed: row * 7.0 + i + 30,
          ),
      ];
      final side = [
        for (var i = 0; i < 4; i++)
          Decal(
            Side.right,
            Rect.fromLTWH(1.2 + i * 2.5, 0.8, 1.2, 1.4),
            DecalKind.window,
            seed: f * 5.0 + i + 90,
          ),
      ];
      final color = f == 0
          ? Mat.stone
          : f.isEven
          ? Mat.plaster
          : Mat.white;
      _box(
        x0,
        y,
        z0,
        split,
        y + storey - 0.2,
        z1,
        color, //
        decals: [
          if (f == 0)
            Decal(Side.front, Rect.fromLTWH(wall / 2 - 1.3, 0, 2.6, 2.4), DecalKind.door)
          else
            ...glass(wall, f),
          if (f != mine) ...side,
        ],
      );
      _box(x0 - 0.3, y + storey - 0.2, z0 - 0.2, x1 + 0.3, y + storey, z1 + 0.35, Mat.white);
      if (f == floors - 1 || t < 1) {
        _track(t, V3(0, y + storey, (z0 + z1) / 2), f * storey, 9);
      }
      if (f == mine) _chosenFlat(split, y, z0, x1, storey, z1);
    }
    height = built * storey;
    for (final x in [-4.0, 0.5, 5.0]) {
      if (built >= floors) _tank(V3(x, floors * storey, -2));
    }
  }

  void _chosenFlat(double x0, double y, double z0, double x1, double storey, double z1) {
    final wall = x1 - x0;
    final count = math.max(1, s.bedrooms.ceil());
    final glow = smooth(s.windows);
    _box(
      x0,
      y,
      z0,
      x1,
      y + storey - 0.2,
      z1, //
      Color.lerp(Mat.plaster, Mat.highlight, glow)!,
      decals: [
        ..._windows(Side.front, wall, count: count, first: 0, bottom: 0.55, high: 1.7),
        for (var i = 0; i < s.bathrooms.ceil(); i++)
          Decal(
            Side.right,
            Rect.fromLTWH(1.0 + i * 1.6, 1.0, 0.75, 0.85),
            DecalKind.smallWindow,
            seed: 50.0 + i,
            show:
                springy(part(s.tank * (s.bathrooms + 1), i.toDouble(), i + 1.4)) *
                part(s.bathrooms, i.toDouble(), i + 1.0),
          ),
      ],
    );
    // Its balcony slides out once the windows are in.
    final out = 1.5 * springy(part(s.windows, 0.5, 1));
    if (out > 0.4) {
      _box(x0 + 0.1, y, z1 + 0.36, x1 - 0.1, y + 0.16, z1 + 0.36 + out, Mat.white);
      _box(
        x0 + 0.1,
        y + 0.16,
        z1 + 0.28 + out,
        x1 - 0.1,
        y + 0.95,
        z1 + 0.36 + out,
        Mat.highlight,
        shadow: false,
      );
    }
  }

  // --- Farm house: low and wide, with a tiled roof, a columned porch and a pool ---

  void _farm() {
    const storey = 3.6;
    final w = width * 0.62, d = depth * 0.34;
    final x0 = -w / 2 - width * 0.06, x1 = x0 + w;
    final z0 = -depth / 2 + 2, z1 = z0 + d;
    final wall = _courses(s.walls, storey);
    if (s.walls > 0) {
      _box(
        x0,
        0,
        z0,
        x1,
        wall,
        z1,
        Mat.plaster, //
        decals: [
          if (s.walls >= 1)
            Decal(
              Side.front,
              Rect.fromLTWH(w / 2 - 0.9, 0, 1.8, 2.7),
              DecalKind.door,
              show: springy(part(s.roof, 0.6, 1)),
            ),
          ...[
            for (final (i, x) in [0.1, 0.27, 0.73, 0.9].indexed)
              Decal(
                Side.front,
                Rect.fromLTWH(w * x - 0.95, 0.7, 1.9, 1.9),
                DecalKind.window,
                seed: i + 1.0,
                show: _pop(s.bedrooms, i),
              ),
          ],
          ..._bathWindows(d, 0, 4, 1.9),
          Decal(Side.front, Rect.fromLTWH(0, 0, w, 0.5), DecalKind.stripe),
          Decal(Side.right, Rect.fromLTWH(0, 0, d, 0.5), DecalKind.stripe),
        ],
      );
      for (final x in [-2.6, -0.95, 0.95, 2.6]) {
        final cx = (x0 + x1) / 2 + x;
        _box(
          cx - 0.17,
          0,
          z1 + 2.1,
          cx + 0.17,
          _courses(s.walls, storey - 0.3),
          z1 + 2.44,
          Mat.white,
        );
      }
    }
    final mid = (x0 + x1) / 2;
    var top = storey;
    if (s.roof > 0) {
      final up = _hoist(s.roof);
      _box(mid - 3.1, storey - 0.3 + up, z1 + 0.62, mid + 3.1, storey + up, z1 + 2.7, Mat.white);
    }
    // A smaller upper floor for five bedrooms or more.
    final more = (s.storeys - 1).clamp(0.0, 1.0);
    final u = s.upper * more;
    final upperHigh = _courses(part(s.upper, 0, 0.55), 3.0) * more;
    if (u > 0.02) {
      _box(
        x0 + w * 0.2,
        storey,
        z0 + 0.3,
        x1 - w * 0.2,
        storey + upperHigh,
        z1 - 0.9,
        Mat.white, //
        decals: _windows(Side.front, w * 0.6, count: 4, first: 4, bottom: 0.7),
      );
      top = storey + upperHigh;
    }
    // One roof over whatever is on top; it lifts off to make room for an upper floor.
    if (s.roof > 0) {
      final up = _hoist(s.roof);
      if (more > 0) {
        _box(x0 - 0.5, storey + up, z0 - 0.4, x0 + w * 0.2, storey + 0.3 + up, z1 + 0.6, Mat.tile);
        _box(x1 - w * 0.2, storey + up, z0 - 0.4, x1 + 0.5, storey + 0.3 + up, z1 + 0.6, Mat.tile);
      }
      _hipRoof(
        mix(x0 - 0.6, x0 + w * 0.2 - 0.5, more),
        top + up,
        z0 - 0.5,
        mix(x1 + 0.6, x1 - w * 0.2 + 0.5, more),
        mix(z1 + 0.6, z1 - 0.4, more),
      );
      _track(s.roof, V3(mid, top + 2 + up, (z0 + z1) / 2), storey, w);
    }
    height = top + 2;
    _tank(V3(x1 - 1.4, more > 0.5 ? storey + 0.3 : 0, more > 0.5 ? (z0 + z1) / 2 : z0 - 1.1));
  }

  void _hipRoof(double x0, double y, double z0, double x1, double z1) {
    const rise = 2.0;
    final base = y * s.rise, peak = (y + rise) * s.rise;
    solids.add(
      Solid(
        V3(x0, base, z0),
        V3(x1, peak, z1),
        color: Mat.tile,
        paint: (canvas, camera) =>
            paintHipRoof(canvas, camera, x0, base, z0, x1, peak, z1, s.night),
      ),
    );
  }

  // --- The plot, the car, the street ---

  void _boundary() {
    final h = 1.7 * springy(s.boundary);
    if (h < 0.05) return;
    const t = 0.2;
    final x0 = -width / 2, x1 = width / 2, z0 = -depth / 2, z1 = depth / 2;
    final gate = math.min(3.4, width * 0.36);
    const c = Mat.plaster;
    final bricks = s.type == HomeType.house ? DecalKind.brick : DecalKind.stripe;
    _box(x0, 0, z0, x0 + t, h, z1 - t, c);
    _box(x1 - t, 0, z0, x1, h, z1 - t, c);
    _box(x0 + t, 0, z0, x1 - t, h, z0 + t, c);
    final g0 = x0 + 0.65, g1 = g0 + gate;
    _box(x0, 0, z1 - t, g0, h + 0.25, z1, Mat.brick);
    _box(
      g1,
      0,
      z1 - t,
      x1,
      h,
      z1,
      c, //
      decals: [Decal(Side.front, Rect.fromLTRB(0, 0, x1 - g1, 0.55), bricks)],
    );
    // The gate slides open for the car, then shuts.
    final open = smooth(part(s.car, 0, 0.18)) * (1 - smooth(part(s.car, 0.8, 1)));
    if (s.boundary >= 1) {
      _box(
        g0 + (gate - 0.3) * open,
        0.08,
        z1 - t * 0.7,
        g1,
        h * 0.96,
        z1 - t * 0.3,
        Mat.metal, //
        decals: [
          Decal(
            Side.front,
            Rect.fromLTRB(0, 0, gate * (1 - open) + 0.3 * open, h * 0.88),
            DecalKind.gate,
          ),
        ],
      );
    }
  }

  /// Where the drive is, so the car can use it and the painter can pave it.
  double get driveX => s.type == HomeType.flat
      ? -width / 2 + 1
      : -width / 2 + 0.65 + math.min(3.4, width * 0.36) / 2;

  void _car() {
    if (s.car <= 0) return;
    final outside = depth / 2 + 7.5;
    final parked = s.type == HomeType.flat
        ? depth / 2 + 1.6
        : math.max(depth / 2 - 4.4, depth * 0.12);
    final z = mix(outside, parked, smooth(part(s.car, 0.12, 0.82)));
    final x = driveX, wide = math.min(0.85, width * 0.12), long = 1.95;
    solids.add(
      Solid(
        V3(x - wide, 0, z - long),
        V3(x + wide, 1.35, z + long),
        color: const Color(0xFFF7F7F5),
        paint: (canvas, camera) => paintCar(canvas, camera, x, z, wide, long, s.night),
      ),
    );
  }

  void _tree(
    double x,
    double z,
    double size,
    double seed, {
    bool jacaranda = false,
    double delay = 0,
  }) {
    final grown = springy(part(s.garden, delay, delay + 0.6));
    if (grown <= 0.02) return;
    final r = 1.5 * size * grown, h = 5.2 * size * grown;
    solids.add(
      Solid(
        V3(x - r, 0, z - r),
        V3(x + r, h, z + r),
        color: const Color(0xFF4F7A4A),
        paint: (canvas, camera) =>
            paintTree(canvas, camera, V3(x, 0, z), size * grown, seed, jacaranda, s.time, s.night),
      ),
    );
  }

  void _trees() {
    final street = depth / 2 + 2.3;
    _tree(width / 2 + 6.2, street, 1.0, 3, jacaranda: true);
    _tree(-width / 2 - 3.4, street, 1.15, 8, jacaranda: true, delay: 0.2);
    _tree(width / 2 + 17, street, 1.05, 5, jacaranda: true, delay: 0.3);
    if (s.type == HomeType.house && width > 9) {
      _tree(width / 2 - 1.9, depth / 2 - 2.0, 0.5, 14, delay: 0.35);
    }
    if (s.type == HomeType.farm) {
      _tree(width / 2 - 2.6, -depth / 2 + 3, 1.2, 21, delay: 0.1);
      _tree(width / 2 - 2.4, depth / 2 - 3, 0.9, 22, delay: 0.3);
      _tree(-width / 2 + 2.2, -depth / 2 + 9, 0.9, 23, delay: 0.4);
      _tree(-width / 2 - 6, -4, 1.5, 24, delay: 0.15);
      _tree(width / 2 + 5, -8, 1.6, 25, delay: 0.25);
    }
  }

  void _neighbours() {
    if (s.type == HomeType.farm) return;
    for (final side in [-1, 1]) {
      for (var i = 0; i < 3; i++) {
        final seed = side * 10.0 + i;
        final w = 9 + noise(seed) * 4,
            h = side > 0 && i == 0 ? 3.6 : 4.6 + (noise(seed + 3) * 3).floor() * 1.5;
        final near = width / 2 + 3.4 + i * 15.5 + (side < 0 ? 2.0 : 0);
        final x0 = side < 0 ? -near - w : near;
        solids.add(
          Solid(
            V3(x0, 0, -depth / 2),
            V3(x0 + w, h, depth * 0.02),
            color: Color.lerp(
              Mat.neighbour,
              noise(seed + 7) > 0.5 ? Mat.brick : Mat.stone,
              noise(seed + 9) * 0.45,
            )!,
            decals: [
              for (var row = 0; row < (h / 3).floor(); row++)
                for (var c = 0; c < 3; c++)
                  Decal(
                    Side.front,
                    Rect.fromLTWH(w * (c + 0.5) / 3 - 0.8, 0.9 + row * 3, 1.6, 1.3),
                    DecalKind.window,
                    seed: seed * 3 + row * 5 + c + 200,
                  ),
              for (var row = 0; row < (h / 3).floor(); row++)
                Decal(
                  Side.right,
                  Rect.fromLTWH(2.5, 0.9 + row * 3, 1.4, 1.3),
                  DecalKind.window,
                  seed: seed * 3 + row + 260,
                ),
            ],
          ),
        );
      }
    }
  }
}
