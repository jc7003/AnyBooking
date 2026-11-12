import 'package:flutter/services.dart';

/// Email 欄位只允許 Email 可用的字元（英數與 @ . _ % + -），
/// 擋掉中文輸入法打出的中文、全形字與空白（docs/10 O2）。
final emailInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9@._%+\-]')),
];
