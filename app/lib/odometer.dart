import 'package:flutter/material.dart';

import 'money.dart';
import 'scene/world.dart';

/// A price whose digits roll like the counter on a petrol pump.
class PriceOdometer extends StatelessWidget {
  const PriceOdometer({
    super.key,
    required this.value,
    required this.finalValue,
    required this.style,
  });

  final double value;

  /// Decides the unit, so it cannot jump from lakh to crore halfway through a roll.
  final int finalValue;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final inCrore = finalValue >= 99.5 * lakh;
    final decimals = inCrore ? 2 : 0;
    // Counted in the smallest digit shown: hundredths of a crore, or whole lakh.
    final units = value / lakh;
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final digitWidth = size * 0.68, height = size * 1.25;
    final digits = units.round().abs().toString().length.clamp(decimals + 1, 8);

    return Semantics(
      label: money(finalValue),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var place = digits - 1; place >= 0; place--) ...[
            if (decimals > 0 && place == decimals - 1)
              SizedBox(
                height: height,
                child: Text('.', style: style.copyWith(height: 1.25)),
              ),
            _Wheel(turn: _turn(units, place), width: digitWidth, height: height, style: style),
          ],
          const SizedBox(width: 10),
          SizedBox(
            height: height,
            child: Text(
              inCrore ? 'crore' : 'lakh',
              style: style.copyWith(fontSize: style.fontSize! * 0.5, height: 1.25 / 0.5 * 0.98),
            ),
          ),
        ],
      ),
    );
  }

  /// How far a wheel has turned, in digits. The lowest wheel clicks over to the next digit just
  /// before it is due. A higher wheel moves with it only when every wheel below shows a 9.
  double _turn(double units, int place) {
    final shifted = units + 0.5; // so the wheels rest on the rounded value
    final whole = shifted.floor();
    final click = smooth(part(shifted - whole, 0.7, 1));
    var scale = 1;
    for (var i = 0; i < place; i++) {
      scale *= 10;
    }
    return whole ~/ scale + (whole % scale == scale - 1 ? click : 0);
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    required this.turn,
    required this.width,
    required this.height,
    required this.style,
  });

  final double turn, width, height;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final digit = turn.floor(), offset = turn - turn.floor();
    Widget face(int d) => SizedBox(
      width: width,
      height: height,
      child: Text(
        '${d % 10}',
        textAlign: TextAlign.center,
        style: style.copyWith(height: 1.25),
        textScaler: MediaQuery.textScalerOf(context),
      ),
    );
    return ClipRect(
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(top: -offset * height, child: face(digit)),
            Positioned(top: (1 - offset) * height, child: face(digit + 1)),
          ],
        ),
      ),
    );
  }
}
