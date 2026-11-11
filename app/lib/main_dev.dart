import 'app/bootstrap.dart';

/// 開發版進入點：
/// flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/dev.json
void main() => bootstrap(expectedEnv: 'dev');
