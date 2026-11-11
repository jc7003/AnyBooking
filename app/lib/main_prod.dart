import 'app/bootstrap.dart';

/// 正式版進入點：
/// flutter run --flavor prod -t lib/main_prod.dart --dart-define-from-file=env/prod.json
void main() => bootstrap(expectedEnv: 'prod');
