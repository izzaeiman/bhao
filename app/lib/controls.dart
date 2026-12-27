import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'area_picker.dart';
import 'models.dart';
import 'money.dart';
import 'theme.dart';

/// Everything a person can say about their home.
class Controls extends StatelessWidget {
  const Controls({
    super.key,
    required this.info,
    required this.home,
    required this.onChanged,
    required this.onEstimate,
    required this.busy,
    this.error,
  });

  final Info info;
  final Home home;
  final ValueChanged<Home> onChanged;
  final VoidCallback onEstimate;
  final bool busy;
  final String? error;

  void _changeType(HomeType type) {
    if (type == home.type) return;
    final limits = info.limits[type]!;
    onChanged(
      Home(
        area: home.area,
        type: type,
        marla: _tidy(limits.typicalMarla),
        bedrooms: limits.typicalBedrooms,
        bathrooms: limits.typicalBathrooms,
      ),
    );
  }

  /// Plots come in round sizes, so the slider moves in steps people actually use.
  static double _tidy(double marla) {
    if (marla < 20) return marla.roundToDouble();
    if (marla < 100) return (marla / 5).round() * 5;
    return (marla / 20).round() * 20;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final limits = info.limits[home.type]!;
    // Equal steps on the slider multiply the size, so 5 and 10 marla are as far apart as 10 and 20.
    final low = math.log(limits.marla.$1), high = math.log(limits.marla.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () async {
            final name = await pickArea(context, info.areas, home.area);
            if (name != null) onChanged(home.copyWith(area: name));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(child: Text(home.area, style: text.headlineSmall)),
                Text('Change area', style: text.titleMedium!.copyWith(color: Hue.jacaranda)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final type in HomeType.values)
              Expanded(
                child: _TypeChoice(
                  type: type,
                  chosen: type == home.type,
                  onTap: () => _changeType(type),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(plotSize(home.marla), style: text.headlineSmall),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${thousands((home.marla * 225).round())} square feet',
                style: text.bodyMedium!.copyWith(color: Hue.faded),
              ),
            ),
          ],
        ),
        Slider(
          value: math.log(home.marla).clamp(low, high),
          min: low,
          max: high,
          semanticFormatterCallback: (v) => plotSize(_tidy(math.exp(v))),
          onChanged: (v) {
            final marla = _tidy(math.exp(v));
            if (marla != home.marla) onChanged(home.copyWith(marla: marla));
          },
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: _Stepper(
                name: 'bedroom',
                value: home.bedrooms,
                limits: limits.bedrooms,
                onChanged: (n) => onChanged(home.copyWith(bedrooms: n)),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: _Stepper(
                name: 'bathroom',
                value: home.bathrooms,
                limits: limits.bathrooms,
                onChanged: (n) => onChanged(home.copyWith(bathrooms: n)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(error!, style: text.bodyMedium!.copyWith(color: Hue.brick)),
          ),
        FilledButton(
          onPressed: busy ? null : onEstimate,
          child: Text(busy ? 'Working out the price' : 'Build it and price it'),
        ),
      ],
    );
  }
}

class _TypeChoice extends StatelessWidget {
  const _TypeChoice({required this.type, required this.chosen, required this.onTap});
  final HomeType type;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colour = chosen ? Hue.jacaranda : Hue.faded;
    return Semantics(
      button: true,
      selected: chosen,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: chosen ? Hue.jacaranda : Hue.line, width: chosen ? 3 : 1),
            ),
          ),
          child: Column(
            children: [
              CustomPaint(size: const Size(40, 34), painter: _TypeSketch(type, colour)),
              const SizedBox(height: 4),
              Text(
                type.label,
                style: TextStyle(
                  fontSize: 14,
                  color: chosen ? Hue.ink : Hue.faded,
                  fontWeight: chosen ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Little line drawings that match the homes in the scene.
class _TypeSketch extends CustomPainter {
  _TypeSketch(this.type, this.colour);
  final HomeType type;
  final Color colour;

  @override
  bool shouldRepaint(_TypeSketch old) => old.colour != colour;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = colour;
    void box(double l, double t, double w, double h) =>
        canvas.drawRect(Rect.fromLTWH(l, t, w, h), pen);
    canvas.drawLine(const Offset(1, 33), const Offset(39, 33), pen);
    switch (type) {
      case HomeType.house:
        box(20, 9, 15, 24);
        canvas.drawRect(const Rect.fromLTWH(14, 4, 6, 29), fill);
        canvas.drawLine(const Offset(3, 20), const Offset(14, 20), pen);
        canvas.drawLine(const Offset(5, 20), const Offset(5, 33), pen);
        box(24, 13, 7, 5);
        box(24, 23, 7, 5);
      case HomeType.flat:
        box(10, 2, 20, 31);
        for (var row = 0; row < 4; row++) {
          for (var c = 0; c < 3; c++) {
            final r = Rect.fromLTWH(13.0 + c * 5.4, 6.0 + row * 6, 3, 3);
            canvas.drawRect(
              r,
              row == 1 && c > 0 ? fill : (Paint()..color = colour.withValues(alpha: 0.35)),
            );
          }
        }
      case HomeType.farm:
        canvas.drawPath(
          Path()
            ..moveTo(2, 17)
            ..lineTo(11, 8)
            ..lineTo(29, 8)
            ..lineTo(38, 17)
            ..close(),
          fill,
        );
        box(5, 17, 30, 16);
        for (final x in [14.0, 20.0, 26.0]) {
          canvas.drawLine(Offset(x, 17), Offset(x, 33), pen);
        }
    }
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.name,
    required this.value,
    required this.limits,
    required this.onChanged,
  });

  final String name;
  final int value;
  final (int, int) limits;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value == 1 ? '1 $name' : '$value ${name}s', style: text.titleMedium),
        const SizedBox(height: 6),
        Row(
          children: [
            _button('−', 'Fewer ${name}s', value > limits.$1 ? () => onChanged(value - 1) : null),
            const SizedBox(width: 8),
            _button('+', 'More ${name}s', value < limits.$2 ? () => onChanged(value + 1) : null),
          ],
        ),
      ],
    );
  }

  Widget _button(String sign, String label, VoidCallback? onPressed) => Expanded(
    child: Semantics(
      label: label,
      button: true,
      excludeSemantics: true,
      onTap: onPressed,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          foregroundColor: Hue.ink,
          side: BorderSide(color: onPressed == null ? Hue.line : Hue.faded),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        child: Text(sign, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w400)),
      ),
    ),
  );
}
