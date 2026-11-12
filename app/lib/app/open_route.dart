import 'package:go_router/go_router.dart';

/// 從通知、推播開啟一個 App 內路由。
/// - 分頁（底部導覽列）內的路由，例如 C08 `/bookings/:id`：用 go 切到該分頁並帶出上一層。
///   從分頁外的畫面 push 分頁內的路由，會造成 go_router 的 page key 重複。
/// - 其他路由（例如 M04、店家頁）：用 push，返回時回到原本的畫面。
void openAppRoute(GoRouter router, String location) {
  final match = router.configuration.findMatch(Uri.parse(location));
  if (match.matches.any((m) => m is ShellRouteMatch)) {
    router.go(location);
  } else {
    router.push(location);
  }
}
