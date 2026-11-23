import 'package:anybooking/core/launch/external_links.dart';

class FakeExternalLinks implements ExternalLinks {
  final opened = <String>[];

  @override
  Future<bool> openMap(String address) async {
    opened.add('map:$address');
    return true;
  }

  @override
  Future<bool> dial(String phone) async {
    opened.add('tel:$phone');
    return true;
  }

  @override
  Future<bool> openWebPage(Uri uri) async {
    opened.add(uri.toString());
    return true;
  }
}
