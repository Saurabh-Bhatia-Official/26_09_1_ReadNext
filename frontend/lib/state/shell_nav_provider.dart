import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Selected destination of the main shell:
/// 0 Home · 1 Tools · 2 Viewer · 3 Queue · 4 Recent · 5 Settings.
class ShellNavNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) {
    if (index >= 0 && index <= 5 && state != index) {
      state = index;
    }
  }
}

final shellNavProvider =
    NotifierProvider<ShellNavNotifier, int>(ShellNavNotifier.new);
