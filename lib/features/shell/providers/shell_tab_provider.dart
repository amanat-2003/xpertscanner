import 'package:flutter/foundation.dart';

/// Tracks which bottom-nav destination is active. Two real tabs (Library,
/// Finder); the central FAB is not a destination, just an action.
class ShellTabProvider extends ChangeNotifier {
  ShellTab _tab = ShellTab.library;
  ShellTab get tab => _tab;

  void setTab(ShellTab tab) {
    if (_tab == tab) return;
    _tab = tab;
    notifyListeners();
  }
}

enum ShellTab { library, finder }
