import 'dart:math' as math;

import '../models.dart';
import 'world.dart';

/// Everything the painter needs to know at one moment. All parts from 0 (absent) to 1 (finished).
class SceneState {
  const SceneState({
    required this.type,
    required this.marla,
    required this.storeys,
    required this.bedrooms,
    required this.bathrooms,
    required this.hills,
    this.night = 0,
    this.time = 0,
    this.rise = 1,
    this.boundary = 1,
    this.walls = 1,
    this.roof = 1,
    this.upper = 1,
    this.windows = 1,
    this.tank = 1,
    this.garden = 1,
    this.car = 1,
    this.crane = 0,
    this.pin = 0,
  });

  final HomeType type;
  final double marla, storeys, bedrooms, bathrooms;

  /// How close the Margalla Hills are. Homes in the northern sectors sit right below them.
  final double hills;
  final double night, time;

  /// The whole home coming up out of the ground when its type changes.
  final double rise;
  final double boundary, walls, roof, upper, windows, tank, garden, car, crane, pin;
}

/// How many storeys a home with this many bedrooms usually needs.
double storeysFor(HomeType type, int bedrooms) => switch (type) {
  HomeType.house =>
    bedrooms <= 2
        ? 1
        : bedrooms <= 5
        ? 2
        : 3,
  HomeType.farm => bedrooms <= 4 ? 1 : 2,
  HomeType.flat => 1,
};

/// The southern edge of the city sits near 33.50 and the foot of the hills near 33.74.
double hillsFor(double latitude) => part(latitude, 33.48, 33.74) * 0.85 + 0.15;

/// The construction sequence. Each step is one of the model's reasons, in the same order, so the
/// price can climb while the thing that causes it is being built.
abstract final class Build {
  static const duration = Duration(milliseconds: 11500);

  static const _starts = [0.06, 0.20, 0.35, 0.60, 0.78];
  static const _ends = [0.18, 0.33, 0.58, 0.76, 0.88];

  /// How many reasons have been counted at [t], as a number from 0 to 5.
  static double steps(double t) {
    var total = 0.0;
    for (var i = 0; i < _starts.length; i++) {
      total += smooth(part(t, _starts[i], _ends[i]));
    }
    return total;
  }

  /// Which reason is being built at [t], or -1 before the first one starts.
  static int current(double t) => _starts.lastIndexWhere((start) => t >= start);

  static SceneState at(double t, Home home, double hills, double time, double finalNight) {
    double during(int step, [double from = 0, double to = 1]) {
      final length = _ends[step] - _starts[step];
      return part(t, _starts[step] + length * from, _starts[step] + length * to);
    }

    const place = 0, size = 1, type = 2, beds = 3, baths = 4;
    return SceneState(
      type: home.type,
      marla: mix(4, home.marla, springy(during(size))),
      storeys: storeysFor(home.type, home.bedrooms),
      bedrooms: home.bedrooms.toDouble(),
      bathrooms: home.bathrooms.toDouble(),
      hills: mix(0.05, hills, springy(during(place))),
      time: time,
      boundary: smooth(during(size, 0.25)),
      walls: during(type, 0, 0.5),
      roof: during(type, 0.42),
      upper: during(beds, 0, 0.8),
      windows: during(beds, 0.45),
      tank: during(baths),
      garden: part(t, 0.86, 0.97),
      car: part(t, 0.88, 1),
      crane: smooth(part(t, 0.30, 0.37)) * (1 - smooth(part(t, 0.885, 0.94))),
      pin: during(place, 0.1) * (1 - part(t, _starts[size], _starts[size] + 0.05)),
      night: finalNight * smooth(part(t, 0.72, 1)),
    );
  }
}

/// Plot width and depth in metres. A marla is 225 square feet, or 20.9 square metres. Very large
/// plots are drawn smaller than life, or the home on them would be a dot.
(double, double) plotSizeOf(HomeType type, double marla) => switch (type) {
  HomeType.flat => (19, 17),
  HomeType.house => () {
    final area = 210 * math.pow(marla / 10, 0.62);
    final width = math.sqrt(area / 1.3);
    return (width, width * 1.3);
  }(),
  HomeType.farm => () {
    final width = math.sqrt(620 * math.pow(marla / 100, 0.35));
    return (width, width * 0.95);
  }(),
};
