/// 推播／通知的 `data.route` → App 內實際要開啟的路由；無法開啟時回傳 null。
String? resolvePushRoute(String? route) {
  if (route == null || !route.startsWith('/') || route.startsWith('//')) {
    return null;
  }
  return route;
}
