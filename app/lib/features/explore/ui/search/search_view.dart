import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../core/error/error_messages.dart';
import '../../../../l10n/app_localizations.dart';
import 'search_view_model.dart';

/// C02 搜尋店家（/search）
class SearchView extends ConsumerStatefulWidget {
  const SearchView({super.key});

  @override
  ConsumerState<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends ConsumerState<SearchView> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  SearchViewModel get _viewModel => ref.read(searchViewModelProvider.notifier);

  /// 打字停下 300ms 後才查詢，避免每個字都送一次
  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => _viewModel.search(text),
    );
  }

  void _onSubmitted(String text) {
    _debounce?.cancel();
    _viewModel.search(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(searchViewModelProvider);
    final results = state.results;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('search.field'),
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            border: InputBorder.none,
          ),
          onChanged: _onChanged,
          onSubmitted: _onSubmitted,
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.isLoading) const LinearProgressIndicator(),
            if (state.error case final error?)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  error.message(l10n),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: switch (results) {
                null => Center(child: Text(l10n.searchPrompt)),
                [] when !state.isLoading => Center(
                  child: Text(l10n.searchNoResults),
                ),
                _ => ListView(
                  children: [
                    for (final shop in results)
                      ListTile(
                        title: Text(shop.name),
                        subtitle: shop.address == null
                            ? null
                            : Text(shop.address!),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(Routes.shop(shop.id)),
                      ),
                  ],
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}
