import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models.dart';
import 'scene_painter.dart';
import 'scene_state.dart';

/// A value that is pulled towards a target by a spring, so changes overshoot a touch and settle.
class _Spring {
  _Spring(this.value);
  double value, _speed = 0;

  void pull(double target, double dt, {double stiffness = 130, double damping = 15}) {
    // Small steps keep the spring stable when a frame takes long.
    for (var left = dt; left > 0; left -= 0.008) {
      final step = math.min(left, 0.008);
      _speed += (stiffness * (target - value) - damping * _speed) * step;
      value += _speed * step;
    }
  }

  void jump(double to) {
    value = to;
    _speed = 0;
  }
}

/// The 3D scene. Drag it to walk around the home.
class HomeView extends StatefulWidget {
  const HomeView({
    super.key,
    required this.home,
    required this.latitude,
    required this.night,
    this.construction,
    this.centreY = 0.6,
  });

  final Home home;
  final double latitude;

  /// 0 is midday, 0.5 is sunset, 1 is night.
  final double night;

  /// The construction sequence, or null to show the finished home.
  final Animation<double>? construction;
  final double centreY;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _time = 0;

  late HomeType _type = widget.home.type;
  late final _marla = _Spring(widget.home.marla);
  late final _storeys = _Spring(storeysFor(widget.home.type, widget.home.bedrooms));
  late final _bedrooms = _Spring(widget.home.bedrooms.toDouble());
  late final _bathrooms = _Spring(widget.home.bathrooms.toDouble());
  late final _hills = _Spring(hillsFor(widget.latitude));
  late final _night = _Spring(widget.night);
  final _rise = _Spring(1);
  final _size = _Spring(1);

  static const _homeYaw = 0.6;
  double _yaw = _homeYaw, _pitch = 0.2, _spin = 0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = now;
    final still = MediaQuery.disableAnimationsOf(context);
    final home = widget.home;
    setState(() {
      if (!still) _time += dt;
      // A new type of home: the old one sinks, then the new one springs up.
      if (_type != home.type) {
        _rise.pull(-0.1, dt, stiffness: 160, damping: 26);
        if (_rise.value < 0.04 || still) {
          _type = home.type;
          _rise.jump(still ? 1 : 0.02);
          _marla.jump(home.marla);
          _storeys.jump(storeysFor(home.type, home.bedrooms));
        }
      } else {
        _rise.pull(1, dt, stiffness: 90, damping: 10);
        _marla.pull(home.marla, dt);
        _storeys.pull(storeysFor(home.type, home.bedrooms), dt, stiffness: 90, damping: 14);
      }
      _bedrooms.pull(home.bedrooms.toDouble(), dt, damping: 20);
      _bathrooms.pull(home.bathrooms.toDouble(), dt, damping: 20);
      _hills.pull(hillsFor(widget.latitude), dt, stiffness: 50, damping: 9);
      _night.pull(widget.night, dt, stiffness: 9, damping: 6);
      _size.pull(widget.construction == null ? 1 : 1.12, dt, stiffness: 14, damping: 8);

      if (!_dragging) {
        _yaw += _spin * dt;
        _spin *= math.exp(-3 * dt);
        if (!still && _spin.abs() < 0.05) {
          // Drift gently around the resting view.
          _yaw += (_homeYaw + math.sin(_time * 0.18) * 0.16 - _yaw) * dt * 0.35;
          _pitch += (0.2 - _pitch) * dt * 0.35;
        }
      }
      _yaw = _yaw.clamp(-1.25, 1.35);
    });
  }

  SceneState get _state {
    final construction = widget.construction;
    if (construction != null) {
      return Build.at(
        construction.value,
        widget.home,
        hillsFor(widget.latitude),
        _time,
        widget.night,
      );
    }
    return SceneState(
      type: _type,
      marla: math.max(1, _marla.value),
      storeys: _storeys.value,
      bedrooms: _bedrooms.value,
      bathrooms: _bathrooms.value,
      hills: _hills.value,
      night: _night.value.clamp(0, 1),
      time: _time,
      rise: math.max(0.01, _rise.value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    return Semantics(
      label:
          'Drawing of a ${home.type.label.toLowerCase()} in ${home.area} with '
          '${home.bedrooms} bedrooms and ${home.bathrooms} bathrooms',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (_) => _dragging = true,
        onPanUpdate: (d) => setState(() {
          _yaw -= d.delta.dx * 0.006;
          _pitch = (_pitch + d.delta.dy * 0.003).clamp(0.09, 0.55);
        }),
        onPanEnd: (d) {
          _dragging = false;
          _spin = (-d.velocity.pixelsPerSecond.dx * 0.004).clamp(-3.0, 3.0);
        },
        onPanCancel: () => _dragging = false,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: ScenePainter(
              state: _state,
              yaw: _yaw,
              pitch: _pitch,
              zoom: _size.value,
              centreY: widget.centreY,
            ),
          ),
        ),
      ),
    );
  }
}
