import 'package:flutter/material.dart';

import 'api.dart';
import 'controls.dart';
import 'models.dart';
import 'result_panel.dart';
import 'scene/home_view.dart';
import 'scene/scene_state.dart';
import 'theme.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.api});
  final BhaoApi api;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  late final _construction = AnimationController(vsync: this, duration: Build.duration)
    ..addListener(() => setState(() {}));
  final _scroll = ScrollController();

  Info? _info;
  Estimate? _estimate;
  String? _error;
  bool _busy = false, _night = false;
  Home _home = const Home(area: 'F-11', type: HomeType.house, marla: 10, bedrooms: 5, bathrooms: 5);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _construction.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final info = await widget.api.info();
      if (mounted) setState(() => _info = info);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _price() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final estimate = await widget.api.estimate(_home);
      if (!mounted) return;
      setState(() => _estimate = estimate);
      _play();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _play() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (MediaQuery.disableAnimationsOf(context)) {
      _construction.value = 1;
    } else {
      _construction.forward(from: 0);
    }
  }

  void _change() {
    _construction.reset();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _estimate = null);
  }

  bool get _building => _estimate != null && !_construction.isCompleted;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth > 820;
          final scene = _scene(context, wide);
          final panel = _panel(context);
          return wide
              ? Row(
                  children: [
                    Expanded(child: scene),
                    SizedBox(width: 420, child: SafeArea(left: false, child: panel)),
                  ],
                )
              : Column(
                  children: [
                    SizedBox(
                      height: box.maxHeight * (box.maxHeight < 700 ? 0.4 : 0.48),
                      child: scene,
                    ),
                    Expanded(child: SafeArea(top: false, child: panel)),
                  ],
                );
        },
      ),
    );
  }

  Widget _scene(BuildContext context, bool wide) {
    final latitude = _info?.area(_home.area).latitude ?? 33.7;
    // The sun has set by the time a home is finished, so its windows can light up.
    final night = _night || _estimate != null ? 0.86 : 0.0;
    return Stack(
      fit: StackFit.expand,
      children: [
        HomeView(
          home: _home,
          latitude: latitude,
          night: night,
          centreY: wide ? 0.6 : 0.64,
          construction: _building ? _construction : null,
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bhao',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 14, color: Color(0x661C2333))],
                  ),
                ),
                const Spacer(),
                if (_estimate == null)
                  _onScene(_night ? 'Day' : 'Night', () => setState(() => _night = !_night)),
                if (_building) _onScene('Skip', () => _construction.value = 1),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _onScene(String label, VoidCallback onPressed) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Hue.ink.withValues(alpha: 0.38),
      minimumSize: const Size(64, 44),
      textStyle: const TextStyle(
        fontFamily: 'ReadexPro',
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    ),
    child: Text(label),
  );

  Widget _panel(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final info = _info;
    final estimate = _estimate;
    final Widget child;
    if (info == null) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What is a home in Islamabad worth?', style: text.headlineSmall),
          const SizedBox(height: 12),
          if (_error == null)
            Text(
              'Getting the list of areas. A sleeping server can take a minute to wake.',
              style: text.bodyLarge,
            )
          else ...[
            Text(_error!, style: text.bodyLarge!.copyWith(color: Hue.brick)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _load, child: const Text('Try again')),
          ],
        ],
      );
    } else if (estimate == null) {
      child = Controls(
        info: info,
        home: _home,
        busy: _busy,
        error: _error,
        onChanged: (home) => setState(() => _home = home),
        onEstimate: _price,
      );
    } else {
      child = ResultPanel(
        home: _home,
        info: info,
        estimate: estimate,
        progress: _construction.value,
        onChange: _change,
        onReplay: _play,
      );
    }
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: child,
    );
  }
}
