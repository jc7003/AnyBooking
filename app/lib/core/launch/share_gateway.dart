import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:share_plus/share_plus.dart';

part 'share_gateway.g.dart';

/// 系統分享選單與儲存到相簿（M11，docs/09 §3.14）。測試時以假的實作替換。
abstract interface class ShareGateway {
  /// 以系統分享選單分享文字
  Future<void> shareText(String text);

  /// 以系統分享選單分享 PNG 圖片
  Future<void> shareImage(Uint8List png, {required String fileName});

  /// 存到相簿（相簿名稱 AnyBooking）。沒有權限或失敗回傳 false
  Future<bool> saveImage(Uint8List png, {required String name});
}

class PlatformShareGateway implements ShareGateway {
  static const _album = 'AnyBooking';

  @override
  Future<void> shareText(String text) =>
      SharePlus.instance.share(ShareParams(text: text));

  @override
  Future<void> shareImage(Uint8List png, {required String fileName}) =>
      SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(png, mimeType: 'image/png')],
          fileNameOverrides: [fileName],
        ),
      );

  @override
  Future<bool> saveImage(Uint8List png, {required String name}) async {
    try {
      // Android 10 以下、iOS 需要權限；已允許時不會再詢問
      if (!await Gal.hasPermission(toAlbum: true) &&
          !await Gal.requestPermission(toAlbum: true)) {
        return false;
      }
      await Gal.putImageBytes(png, album: _album, name: name);
      return true;
    } on GalException catch (e) {
      debugPrint('Save image failed: ${e.type}');
      return false;
    }
  }
}

@Riverpod(keepAlive: true)
ShareGateway shareGateway(Ref ref) => PlatformShareGateway();
