import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'pending_route.g.dart';

/// 等使用者進入主畫面後才要開啟的路由。
///
/// 冷啟動時路由還在啟動頁／登入頁，直接導航會被登入流程的 redirect 蓋掉，
/// 所以先記在這裡，由 [PushHandler] 在離開啟動流程後開啟。
/// 用於推播（docs/07 §2.2）與分享連結（docs/09 §4.3）。
class PendingRoute {
  String? target;
}

@Riverpod(keepAlive: true)
PendingRoute pendingRoute(Ref ref) => PendingRoute();
