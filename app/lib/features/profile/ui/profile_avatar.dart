import 'package:flutter/material.dart';

/// 圓形大頭貼；沒有圖片時顯示名稱的第一個字（docs/09 §3.11）
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.radius = 40,
  });

  final String name;
  final String? imageUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? null : trimmed.characters.first;
    final url = imageUrl;
    return CircleAvatar(
      radius: radius,
      foregroundImage: url == null ? null : NetworkImage(url),
      // 圖片讀取失敗時退回顯示文字
      onForegroundImageError: url == null ? null : (_, _) {},
      child: initial == null
          ? Icon(Icons.person_outline, size: radius)
          : Text(initial, style: TextStyle(fontSize: radius * 0.8)),
    );
  }
}
