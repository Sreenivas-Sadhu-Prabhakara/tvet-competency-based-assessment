import 'package:flutter/widgets.dart';

import '../data/register_store.dart';

/// Hands the record down the tree and rebuilds what depends on it.
class RegisterScope extends InheritedNotifier<RegisterStore> {
  const RegisterScope({
    required RegisterStore super.notifier,
    required super.child,
    super.key,
  });

  static RegisterStore of(BuildContext context) {
    final store = context
        .dependOnInheritedWidgetOfExactType<RegisterScope>()
        ?.notifier;
    assert(store != null, 'No RegisterScope above this widget');
    return store!;
  }

  static RegisterStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<RegisterScope>();
    assert(scope?.notifier != null, 'No RegisterScope above this widget');
    return scope!.notifier!;
  }
}
