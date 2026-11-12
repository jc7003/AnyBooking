import 'dart:typed_data';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/shop_repository.dart';
import '../../domain/shop.dart';

part 'shop_profile_view_model.freezed.dart';
part 'shop_profile_view_model.g.dart';

@freezed
abstract class ShopProfileState with _$ShopProfileState {
  const factory ShopProfileState({
    required Shop shop,
    @Default(false) bool isSaving,
    @Default(false) bool isUploading,
    @Default(false) bool nameMissing,
    AppErrorCode? error,

    /// 想公開但條件不足時，列出缺少的項目（docs/09 §3.3）
    ShopSetupProgress? publishBlockedBy,

    /// 每次儲存成功 +1，View 用來顯示「已儲存」
    @Default(0) int savedCount,
  }) = _ShopProfileState;
}

/// M05 店家資料：名稱、介紹、地址、電話、封面照、是否公開。
@riverpod
class ShopProfileViewModel extends _$ShopProfileViewModel {
  @override
  Future<ShopProfileState> build() async {
    final userId = ref.read(authRepositoryProvider).currentUser?.id;
    if (userId == null) throw const AppException(AppErrorCode.notAuthenticated);
    final shop = await ref.read(shopRepositoryProvider).fetchMine(userId);
    if (shop == null) throw const AppException(AppErrorCode.notFound);
    return ShopProfileState(shop: shop);
  }

  ShopRepository get _repository => ref.read(shopRepositoryProvider);

  void _emit(ShopProfileState next) {
    if (ref.mounted) state = AsyncData(next);
  }

  String coverUrl(String path) => _repository.coverUrl(path);

  static String? _blankToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> save({
    required String name,
    required String description,
    required String address,
    required String phone,
  }) async {
    final current = state.value;
    if (current == null || current.isSaving) return;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      _emit(current.copyWith(nameMissing: true, error: null));
      return;
    }

    _emit(current.copyWith(isSaving: true, nameMissing: false, error: null));
    try {
      final shop = await _repository.updateProfile(
        current.shop.id,
        name: trimmedName,
        description: _blankToNull(description),
        address: _blankToNull(address),
        phone: _blankToNull(phone),
      );
      if (!ref.mounted) return;
      ref.invalidate(myShopProvider);
      _emit(
        current.copyWith(
          shop: shop,
          isSaving: false,
          savedCount: current.savedCount + 1,
        ),
      );
    } on AppException catch (e) {
      _emit(current.copyWith(isSaving: false, error: e.code));
    }
  }

  /// [bytes] 由 View 從相簿選取（已縮到最長邊 1600px）
  Future<void> uploadCover(Uint8List bytes, String fileExtension) async {
    final current = state.value;
    if (current == null || current.isUploading) return;
    _emit(current.copyWith(isUploading: true, error: null));
    try {
      final shop = await _repository.uploadCover(
        current.shop,
        bytes: bytes,
        fileExtension: fileExtension,
      );
      if (!ref.mounted) return;
      ref.invalidate(myShopProvider);
      _emit(current.copyWith(shop: shop, isUploading: false));
    } on AppException catch (e) {
      _emit(current.copyWith(isUploading: false, error: e.code));
    }
  }

  /// 公開需要至少 1 個上架中的服務 + 1 個營業時段；取消公開不受限制
  Future<void> setPublished(bool published) async {
    final current = state.value;
    if (current == null || current.isSaving) return;
    _emit(
      current.copyWith(isSaving: true, error: null, publishBlockedBy: null),
    );
    try {
      if (published) {
        final progress = await _repository.fetchSetupProgress(current.shop.id);
        if (!progress.canPublish) {
          _emit(current.copyWith(isSaving: false, publishBlockedBy: progress));
          return;
        }
      }
      final shop = await _repository.setPublished(
        current.shop.id,
        published: published,
      );
      if (!ref.mounted) return;
      ref.invalidate(myShopProvider);
      _emit(current.copyWith(shop: shop, isSaving: false));
    } on AppException catch (e) {
      _emit(current.copyWith(isSaving: false, error: e.code));
    }
  }
}
