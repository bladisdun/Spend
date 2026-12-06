import 'package:flutter/foundation.dart';

/// Pestaña activa del Shell. Permite saltar a otra pestaña desde cualquier pantalla.
class ShellTab {
  static const home = 0;
  static const wallets = 1;
  static const summary = 2;
  static const budgets = 3;
  static const shopping = 4;
}

final ValueNotifier<int> shellTab = ValueNotifier<int>(ShellTab.home);
