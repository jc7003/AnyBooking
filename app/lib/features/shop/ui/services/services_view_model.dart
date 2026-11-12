import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../data/service_repository.dart';
import '../../data/shop_repository.dart';
import '../../domain/service.dart';

part 'services_view_model.freezed.dart';
part 'services_view_model.g.dart';

@freezed
abstract class ServicesState with _$ServicesState {
  const factory ServicesState({
    required String shopId,
    required List<Service> services,
    @Default(false) bool isBusy,
    AppErrorCode? error,
  }) = _ServicesState;
}

/// M06 服務項目：列表、新增／編輯／刪除、拖曳排序。M01 引導流程也嵌入這個畫面。
@riverpod
class ServicesViewModel extends _$ServicesViewModel {
  @override
  Future<ServicesState> build() async {
    final shop = await fetchMyShopOrThrow(ref);
    final services = await _repository.fetchAll(shop.id);
    return ServicesState(shopId: shop.id, services: services);
  }

  ServiceRepository get _repository => ref.read(serviceRepositoryProvider);

  void _emit(ServicesState next) {
    if (ref.mounted) state = AsyncData(next);
  }

  /// 新增或更新。成功回傳 true（View 關閉表單）；驗證不通過或失敗回傳 false。
  Future<bool> save(ServiceDraft draft) async {
    final current = state.value;
    if (current == null || current.isBusy || !draft.isValid) return false;
    _emit(current.copyWith(isBusy: true, error: null));
    try {
      final List<Service> services;
      if (draft.id == null) {
        final lastOrder = current.services.fold<int>(
          0,
          (max, s) => s.sortOrder > max ? s.sortOrder : max,
        );
        final created = await _repository.create(
          current.shopId,
          draft,
          sortOrder: lastOrder + 1,
        );
        services = [...current.services, created];
      } else {
        final updated = await _repository.update(draft);
        services = [
          for (final s in current.services) s.id == updated.id ? updated : s,
        ];
      }
      _emit(current.copyWith(services: services, isBusy: false));
      return true;
    } on AppException catch (e) {
      _emit(current.copyWith(isBusy: false, error: e.code));
      return false;
    }
  }

  Future<bool> delete(String serviceId) async {
    final current = state.value;
    if (current == null || current.isBusy) return false;
    _emit(current.copyWith(isBusy: true, error: null));
    try {
      await _repository.delete(serviceId);
      _emit(
        current.copyWith(
          services: [
            for (final s in current.services)
              if (s.id != serviceId) s,
          ],
          isBusy: false,
        ),
      );
      return true;
    } on AppException catch (e) {
      _emit(current.copyWith(isBusy: false, error: e.code));
      return false;
    }
  }

  /// 拖曳排序：把 [oldIndex] 的服務移到 [newIndex]（移除後的位置，
  /// 即 [ReorderableListView.onReorderItem] 的規則）。
  /// 先更新畫面再寫入；失敗時重新讀取，避免畫面與資料庫不一致。
  Future<void> reorder(int oldIndex, int newIndex) async {
    final current = state.value;
    if (current == null || current.isBusy || oldIndex == newIndex) return;

    final list = [...current.services];
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    final reordered = [
      for (var i = 0; i < list.length; i++) list[i].copyWith(sortOrder: i + 1),
    ];
    _emit(current.copyWith(services: reordered, error: null));

    try {
      await _repository.reorder([for (final s in reordered) s.id]);
    } on AppException catch (e) {
      if (!ref.mounted) return;
      try {
        final fresh = await _repository.fetchAll(current.shopId);
        _emit(current.copyWith(services: fresh, error: e.code));
      } on AppException {
        _emit(current.copyWith(error: e.code));
      }
    }
  }
}
