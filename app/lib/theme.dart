import 'package:flutter/material.dart';

/// Colours taken from Islamabad itself: marble floors, Margalla green, brick, and the jacaranda
/// trees that turn the avenues violet every spring.
abstract final class Hue {
  static const ink = Color(0xFF1C2333);
  static const faded = Color(0xFF5A6275);
  static const marble = Color(0xFFF3F4F1);
  static const line = Color(0xFFD5D8D8);
  static const jacaranda = Color(0xFF5B4B9A);
  static const petal = Color(0xFF9C8BD6);
  static const margalla = Color(0xFF2C6A4C);
  static const brick = Color(0xFFA8432C);
}

ThemeData bhaoTheme() {
  const text = TextTheme(
    displaySmall: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, height: 1.05),
    headlineSmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, height: 1.25),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3),
    bodyLarge: TextStyle(fontSize: 16, height: 1.45),
    bodyMedium: TextStyle(fontSize: 14, height: 1.45),
    labelLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
  );
  return ThemeData(
    fontFamily: 'ReadexPro',
    colorScheme: ColorScheme.fromSeed(
      seedColor: Hue.jacaranda,
      primary: Hue.jacaranda,
      surface: Hue.marble,
      onSurface: Hue.ink,
    ),
    scaffoldBackgroundColor: Hue.marble,
    textTheme: text.apply(bodyColor: Hue.ink, displayColor: Hue.ink),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        textStyle: const TextStyle(
          fontFamily: 'ReadexPro',
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 5,
      activeTrackColor: Hue.jacaranda,
      inactiveTrackColor: Hue.line,
      thumbColor: Hue.jacaranda,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 12),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 22),
    ),
  );
}
