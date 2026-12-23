import 'package:flutter/widgets.dart';

/// En el teléfono, los sondeos automáticos se pausan con la app en segundo plano.
bool adminPageIsVisible() {
  final state = WidgetsBinding.instance.lifecycleState;
  return state == null || state == AppLifecycleState.resumed;
}
