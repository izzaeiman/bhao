import 'package:flutter/material.dart';

import 'api.dart';
import 'home_page.dart';
import 'theme.dart';

void main() => runApp(BhaoApp(api: BhaoApi()));

class BhaoApp extends StatelessWidget {
  const BhaoApp({super.key, required this.api});
  final BhaoApi api;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Bhao',
    debugShowCheckedModeBanner: false,
    theme: bhaoTheme(),
    home: HomePage(api: api),
  );
}
