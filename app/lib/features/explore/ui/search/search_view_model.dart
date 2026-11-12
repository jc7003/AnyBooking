import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/error/app_error_code.dart';
import '../../../../core/error/app_exception.dart';
import '../../../shop/domain/shop.dart';
import '../../data/explore_repository.dart';

part 'search_view_model.freezed.dart';
part 'search_view_model.g.dart';

@freezed
abstract class SearchState with _$SearchState {
  const factory SearchState({
    @Default('') String query,

    /// null = 尚未搜尋（顯示提示文字）
    List<Shop>? results,
    @Default(false) bool isLoading,
    AppErrorCode? error,
  }) = _SearchState;
}

/// C02 搜尋店家：依名稱搜尋（docs/09 §2）
@riverpod
class SearchViewModel extends _$SearchViewModel {
  /// 每次搜尋遞增；回應回來時若已有更新的搜尋，就丟棄舊結果
  var _latest = 0;

  @override
  SearchState build() => const SearchState();

  Future<void> search(String query) async {
    final trimmed = query.trim();
    final request = ++_latest;
    if (trimmed.isEmpty) {
      state = const SearchState();
      return;
    }
    state = state.copyWith(query: trimmed, isLoading: true, error: null);
    try {
      final shops = await ref
          .read(exploreRepositoryProvider)
          .searchShops(trimmed);
      if (!ref.mounted || request != _latest) return;
      state = state.copyWith(results: shops, isLoading: false);
    } on AppException catch (e) {
      if (!ref.mounted || request != _latest) return;
      state = state.copyWith(isLoading: false, error: e.code);
    }
  }
}
