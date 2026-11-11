import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/error/app_exception.dart';
import '../../core/error/error_messages.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../l10n/app_localizations.dart';

/// S01 啟動頁（/）：讀取個人資料期間顯示；讀取失敗時可重試。
/// 導向由路由的 redirect 決定。
class SplashView extends ConsumerWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(myProfileProvider);

    return Scaffold(
      body: Center(
        child: profile.hasError
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(AppException.from(profile.error!).code.message(l10n)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(myProfileProvider),
                    child: Text(l10n.retry),
                  ),
                ],
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}
