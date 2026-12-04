import 'dart:typed_data';

import 'package:anybooking/core/launch/share_gateway.dart';

/// 記錄分享與儲存的呼叫
class FakeShareGateway implements ShareGateway {
  final calls = <String>[];
  bool saveSucceeds = true;

  @override
  Future<void> shareText(String text) async => calls.add('text:$text');

  @override
  Future<void> shareImage(Uint8List png, {required String fileName}) async =>
      calls.add('image:$fileName');

  @override
  Future<bool> saveImage(Uint8List png, {required String name}) async {
    calls.add('save:$name');
    return saveSucceeds;
  }
}
