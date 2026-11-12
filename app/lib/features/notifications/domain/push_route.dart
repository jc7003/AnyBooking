import '../../../app/routes.dart';

/// 推播／通知的 `data.route` → App 內實際要開啟的路由；無法開啟時回傳 null。
/// 對話（/chats/:id）在 M7 完成前先開啟對話列表。
String? resolvePushRoute(String? route) {
  if (route == null || !route.startsWith('/') || route.startsWith('//')) {
    return null;
  }
  if (route.startsWith('${Routes.chats}/')) return Routes.chats;
  return route;
}
