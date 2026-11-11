/// 執行環境設定，由 `--dart-define-from-file=env/<環境>.json` 在編譯時傳入。
///
/// 範本見 `env/example.json`；實際的 env 檔不進版控。
class Env {
  const Env._();

  /// `dev` 或 `prod`
  static const appEnv = String.fromEnvironment('APP_ENV');
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Google 登入用的 Web 用戶端 ID（可公開）。空字串 = 不提供 Google 登入。
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  static bool get isProd => appEnv == 'prod';

  /// 啟動時檢查：設定缺漏、或進入點與 env 檔不一致（例如用 dev 設定跑正式版）時直接中止。
  static void ensureValid({required String expectedEnv}) {
    final missing = [
      if (appEnv.isEmpty) 'APP_ENV',
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabasePublishableKey.isEmpty) 'SUPABASE_PUBLISHABLE_KEY',
    ];
    if (missing.isNotEmpty) {
      throw StateError(
        'Missing ${missing.join(', ')}. '
        'Run with --dart-define-from-file=env/$expectedEnv.json',
      );
    }
    if (appEnv != expectedEnv) {
      throw StateError(
        'APP_ENV is "$appEnv" but this entry point expects "$expectedEnv".',
      );
    }
  }
}
