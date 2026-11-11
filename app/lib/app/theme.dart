import 'package:flutter/material.dart';

/// App 主題。主色之後要換只需改 [_seedColor]。
class AppTheme {
  const AppTheme._();

  static const _seedColor = Color(0xFF2F6F73);

  static ThemeData light() =>
      ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: _seedColor));

  static ThemeData dark() => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
    ),
  );
}
