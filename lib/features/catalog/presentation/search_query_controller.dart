import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';

/// Debounced search term.
///
/// The debounce lives in the controller, not in the widget: the text field just
/// reports every keystroke, and only the *settled* value becomes state. Because
/// the catalog watches this provider, one settled value == one network call.
class SearchQueryController extends Notifier<String> {
  Timer? _debounce;

  @override
  String build() {
    ref.onDispose(() => _debounce?.cancel());
    return '';
  }

  /// Called on every keystroke.
  void onChanged(String rawValue) {
    _debounce?.cancel();
    final value = rawValue.trim();
    if (value == state) {
      return;
    }
    _debounce = Timer(AppConfig.searchDebounce, () {
      state = value;
    });
  }

  /// Clear button: applies immediately, no debounce.
  void clear() {
    _debounce?.cancel();
    state = '';
  }
}

final searchQueryProvider =
    NotifierProvider.autoDispose<SearchQueryController, String>(
      SearchQueryController.new,
    );
