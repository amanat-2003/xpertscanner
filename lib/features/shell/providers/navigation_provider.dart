import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Tracks the active tab and FAB visibility (hide on scroll-down, show on scroll-up).
class NavigationProvider extends ChangeNotifier {
  int _currentIndex = 0;
  bool _fabVisible = true;

  int get currentIndex => _currentIndex;
  bool get fabVisible => _fabVisible;

  void setIndex(int index) {
    if (_currentIndex == index) return;
    _currentIndex = index;
    // Re-show FAB when switching tabs.
    _fabVisible = true;
    notifyListeners();
  }

  void onScroll(ScrollNotification notification) {
    if (notification is UserScrollNotification) {
      final shouldHide = notification.direction == ScrollDirection.forward;
      if (shouldHide == _fabVisible) {
        _fabVisible = !shouldHide;
        notifyListeners();
      }
    }
  }
}
