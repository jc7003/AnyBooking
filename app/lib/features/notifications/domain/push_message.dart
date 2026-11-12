/// 收到的推播（docs/06 §10 的 data 欄位）。只是提示，畫面一律重新查詢。
class PushMessage {
  const PushMessage({this.title, this.body, this.route, this.type});

  final String? title;
  final String? body;

  /// 點擊後前往的路由，例如 `/bookings/<id>`
  final String? route;

  /// 通知類型，例如 `booking_confirmed`
  final String? type;
}
