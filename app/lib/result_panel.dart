import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'money.dart';
import 'odometer.dart';
import 'scene/scene_state.dart';
import 'scene/world.dart';
import 'theme.dart';

/// The price, and everything behind it. It fills in line by line while the home is being built.
class ResultPanel extends StatelessWidget {
  const ResultPanel({
    super.key,
    required this.home,
    required this.info,
    required this.estimate,
    required this.progress,
    required this.onChange,
    required this.onReplay,
  });

  final Home home;
  final Info info;
  final Estimate estimate;

  /// Where the construction has got to, from 0 to 1.
  final double progress;
  final VoidCallback onChange, onReplay;

  bool get _done => progress >= 1;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final steps = Build.steps(progress);
    final quiet = text.bodyMedium!.copyWith(color: Hue.faded);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_caption(), style: text.titleMedium!.copyWith(color: Hue.faded)),
        PriceOdometer(
          // Rounded at the end so the wheels stop squarely on a digit.
          value: steps >= estimate.reasons.length
              ? (estimate.price / lakh).roundToDouble() * lakh
              : estimate.priceAfter(steps),
          finalValue: estimate.price,
          style: text.displaySmall!,
        ),
        const SizedBox(height: 14),
        _reasons(text, steps),
        _Reveal(
          show: _done,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 18),
              Text(
                'Likely between ${money(estimate.low)} and ${money(estimate.high)}.',
                style: text.bodyLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'This is an asking price from ${monthName(estimate.pricesAsOf)}, when the listings '
                'were collected. Prices today are different.',
                style: quiet,
              ),
              if (estimate.note != null) ...[
                const SizedBox(height: 8),
                Text(estimate.note!, style: text.bodyMedium!.copyWith(color: Hue.brick)),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(onPressed: onChange, child: const Text('Change the home')),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: onReplay,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(110, 56),
                      foregroundColor: Hue.jacaranda,
                      side: const BorderSide(color: Hue.jacaranda),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      textStyle: text.labelLarge,
                    ),
                    child: const Text('Replay'),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text('Similar homes that were listed', style: text.titleMedium),
              const SizedBox(height: 4),
              if (estimate.similar.isEmpty) Text('None in this area.', style: quiet),
              for (final h in estimate.similar) _similar(h, text, quiet),
              const SizedBox(height: 28),
              Text('How far off can it be?', style: text.titleMedium),
              const SizedBox(height: 6),
              Text(
                'Tested on ${thousands(info.testedHomes)} newer listings it had never seen, this is how far '
                'each guess was from the asking price, on average.',
                style: quiet,
              ),
              const SizedBox(height: 12),
              _Bar(
                label: 'This model',
                value: info.averageError,
                most: info.baselineError,
                colour: Hue.jacaranda,
              ),
              const SizedBox(height: 10),
              _Bar(
                label: 'Local rate per marla',
                value: info.baselineError,
                most: info.baselineError,
                colour: Hue.faded,
              ),
              const SizedBox(height: 12),
              Text(
                '${info.rangePercent}% of the asking prices fell inside their likely range.',
                style: text.bodyMedium,
              ),
              // Without enough homes of this type here, the local rate means nothing.
              if (estimate.note == null) ...[
                const SizedBox(height: 4),
                Text(
                  'The local rate would put this home at ${money(estimate.areaRatePrice)}.',
                  style: text.bodyMedium,
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'Prices come from ${thousands(info.listings)} Zameen.com listings published by Open Data '
                'Pakistan under CC BY. An estimate is not a valuation.',
                style: quiet,
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _caption() {
    if (_done) return '${home.type.label} in ${home.area}';
    final current = Build.current(progress);
    if (current < 0) return 'A typical home in Islamabad';
    final reason = estimate.reasons[current];
    final what = switch (reason.key) {
      'location' => 'Being in ${reason.label}',
      'size' =>
        home.type == HomeType.flat
            ? 'A size of ${plotSize(home.marla)}'
            : 'A plot of ${plotSize(home.marla)}',
      'type' => 'Being a ${reason.label.toLowerCase()}',
      _ => reason.label,
    };
    if (reason.amount.abs() < lakh / 2) return '$what changes almost nothing';
    final plural = reason.key.endsWith('rooms') && !reason.label.startsWith('1 ');
    final verb = reason.amount > 0
        ? (plural ? 'add' : 'adds')
        : (plural ? 'take off' : 'takes off');
    return '$what $verb ${money(reason.amount)}';
  }

  Widget _reasons(TextTheme text, double steps) {
    final most = estimate.reasons.map((r) => r.amount.abs()).reduce(math.max);
    return Column(
      children: [
        _ReasonRow(
          label: 'Typical Islamabad home',
          trailing: money(estimate.start),
          show: 1,
          bar: false,
        ),
        for (final (i, reason) in estimate.reasons.indexed)
          _ReasonRow(
            label: reason.key != 'size'
                ? reason.label
                : home.type == HomeType.flat
                ? plotSize(home.marla)
                : '${plotSize(home.marla)} plot',
            trailing: '${reason.amount < 0 ? '−' : '+'} ${money(reason.amount)}',
            colour: reason.amount < 0 ? Hue.brick : Hue.margalla,
            share: reason.amount / most,
            show: _done ? 1 : part(steps, i.toDouble(), i + 1),
          ),
      ],
    );
  }

  Widget _similar(SimilarHome h, TextTheme text, TextStyle quiet) {
    final rooms = h.bedrooms == null
        ? ''
        : h.bedrooms == 1
        ? ', 1 bedroom'
        : ', ${h.bedrooms} bedrooms';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Hue.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${plotSize(h.marla)}$rooms', style: text.bodyLarge),
                Text('Listed ${monthName(h.listed)}', style: quiet),
              ],
            ),
          ),
          Text(money(h.price), style: text.titleMedium),
        ],
      ),
    );
  }
}

/// One line of the explanation. The bar grows left or right from the middle.
class _ReasonRow extends StatelessWidget {
  const _ReasonRow({
    required this.label,
    required this.trailing,
    required this.show,
    this.colour = Hue.ink,
    this.share = 0,
    this.bar = true,
  });

  final String label, trailing;
  final bool bar;
  final Color colour;

  /// Size against the biggest reason, from -1 to 1.
  final double share;
  final double show;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Opacity(
      opacity: math.min(1, 0.12 + show * 2),
      child: SizedBox(
        height: 34,
        child: Row(
          children: [
            Expanded(
              flex: 9,
              child: Text(
                label,
                style: text.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (bar)
              Expanded(
                flex: 6,
                child: CustomPaint(
                  size: const Size(double.infinity, 12),
                  painter: _ReasonBar(share * show, colour),
                ),
              ),
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(102),
              child: Text(
                show > 0 ? trailing : '',
                textAlign: TextAlign.end,
                style: text.bodyMedium!.copyWith(color: colour, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReasonBar extends CustomPainter {
  _ReasonBar(this.share, this.colour);
  final double share;
  final Color colour;

  @override
  bool shouldRepaint(_ReasonBar old) => old.share != share || old.colour != colour;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    canvas.drawLine(
      Offset(middle, -3),
      Offset(middle, size.height + 3),
      Paint()..color = Hue.faded.withValues(alpha: 0.45),
    );
    final end = middle + share * (middle - 2);
    canvas.drawRect(
      Rect.fromLTRB(math.min(middle, end), 0, math.max(middle, end), size.height),
      Paint()..color = colour,
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.value, required this.most, required this.colour});
  final String label;
  final int value, most;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: text.bodyMedium)),
            Text(money(value), style: text.titleMedium),
          ],
        ),
        const SizedBox(height: 4),
        FractionallySizedBox(
          widthFactor: value / most,
          child: Container(height: 10, color: colour),
        ),
      ],
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({required this.show, required this.child});
  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: !show,
    child: IgnorePointer(
      ignoring: !show,
      child: AnimatedOpacity(
        opacity: show ? 1 : 0,
        duration: const Duration(milliseconds: 500),
        child: child,
      ),
    ),
  );
}
