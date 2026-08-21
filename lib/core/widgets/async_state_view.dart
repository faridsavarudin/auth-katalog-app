import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_state_views.dart';

/// Renders the three states of an [AsyncValue] in one place so that every
/// screen gets loading / error+retry for free and none of them can render a
/// blank body on failure.
///
/// Data wins over a pending refresh on purpose: a pull-to-refresh keeps the
/// current list visible instead of flashing a spinner.
class AsyncStateView<T> extends StatelessWidget {
  const AsyncStateView({
    super.key,
    required this.value,
    required this.onRetry,
    required this.data,
    this.loading,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T value) data;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) {
      return data(value.requireValue);
    }
    if (value.hasError) {
      return AppErrorView(error: value.error!, onRetry: onRetry);
    }
    return loading ?? const AppLoadingView();
  }
}
