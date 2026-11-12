import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

part 'external_links.g.dart';

/// 開啟外部 App（地圖、電話）。測試時換成假的實作。
abstract interface class ExternalLinks {
  /// 以地址開啟地圖導航；無法開啟時回傳 false
  Future<bool> openMap(String address);

  /// 開啟撥號畫面；無法開啟時回傳 false
  Future<bool> dial(String phone);
}

class UrlLauncherLinks implements ExternalLinks {
  @override
  Future<bool> openMap(String address) => _open(
    Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': address,
    }),
  );

  @override
  Future<bool> dial(String phone) =>
      _open(Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+]'), '')));

  static Future<bool> _open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

@Riverpod(keepAlive: true)
ExternalLinks externalLinks(Ref ref) => UrlLauncherLinks();
