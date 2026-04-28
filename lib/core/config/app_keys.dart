import 'package:flutter/material.dart';

/// Global keys reachable without a BuildContext.
///
/// Used so the global error handler can show snackbars from outside the widget
/// tree, and so the router can navigate from background callbacks.
class AppKeys {
  static final GlobalKey<ScaffoldMessengerState> scaffoldMessenger =
      GlobalKey<ScaffoldMessengerState>();
  static final GlobalKey<NavigatorState> rootNavigator =
      GlobalKey<NavigatorState>();
}
