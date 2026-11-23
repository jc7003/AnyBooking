import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/env.dart';
import '../features/calendar_sync/ui/calendar_sync_host.dart';
import '../features/notifications/data/push_registration.dart';
import '../l10n/app_localizations.dart';
import 'push_handler.dart';
import 'router.dart';
import 'telemetry_user_sync.dart';
import 'theme.dart';

/// 介面固定為繁體中文（台灣）。
const appLocale = Locale.fromSubtags(
  languageCode: 'zh',
  scriptCode: 'Hant',
  countryCode: 'TW',
);

class AnyBookingApp extends ConsumerWidget {
  const AnyBookingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 登入後註冊推播 token（docs/07 §2.1）
    ref.watch(pushRegistrationProvider);
    // 當機回報與事件分析的使用者 ID（docs/02 §9）
    ref.watch(telemetryUserSyncProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: !Env.isProd,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: appLocale,
      supportedLocales: const [appLocale],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => CalendarSyncHost(
        child: PushHandler(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
