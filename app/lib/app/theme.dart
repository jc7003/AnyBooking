import 'package:flutter/material.dart';

/// App 主題。主色之後要換只需改 [_seedColor]。
class AppTheme {
  const AppTheme._();

  /// 種子色。實際主色由 [ColorScheme.fromSeed] 算出：淺色 primary `#00696E`、
  /// surface `#F4FAFA`；深色 surface `#0E1415`。改這裡時要重新計算並更新
  /// Android 的 `res/values/colors.xml`、`res/values-night/colors.xml` 與
  /// `tool/brand/generate.py` 的 `ANDROID_BRAND`（docs/02 §12）。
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
