import 'package:flutter/foundation.dart';
import 'package:flutter_pecha/core/config/router/app_routes.dart';
import 'package:go_router/go_router.dart';

/// Whether the Simple Home is under whatever [router] shows. It opens nothing
/// but its own prayers, so links and notification taps are ignored there.
bool isOnSimpleHome(GoRouter router) {
  final configuration = router.routerDelegate.currentConfiguration;
  return configuration.isNotEmpty &&
      configuration.uri.pathSegments.firstOrNull ==
          AppRoutes.simpleHome.substring(1);
}

/// Runs [navigate] once [router] has left the splash, or at once when it
/// already has.
///
/// While the splash is up (auth still loading, or the launch intro holding
/// it; see `splashHoldProvider`) the route guard sends every navigation to
/// `/splash` and does not remember where it was headed. Anything that
/// navigates on its own, rather than from a tap inside the app, goes through
/// here: deep links, Airbridge links and notification taps. It then lands
/// once the splash has made way, on top of the screen the splash exits to,
/// so Back returns there instead of to the splash.
///
/// Watches the router's base location, which ignores pushed pages. Each call
/// runs [navigate] exactly once; calls made while waiting run in order. On
/// the Simple Home [navigate] is dropped instead (see [isOnSimpleHome]).
/// Returns true when there was nothing to wait for.
bool runWhenOffSplash(GoRouter router, VoidCallback navigate) {
  final delegate = router.routerDelegate;

  bool offSplash() {
    final configuration = delegate.currentConfiguration;
    return configuration.isNotEmpty &&
        configuration.uri.path != AppRoutes.splash;
  }

  void run() {
    if (!isOnSimpleHome(router)) navigate();
  }

  if (offSplash()) {
    run();
    return true;
  }

  void onRouterChanged() {
    if (!offSplash()) return;
    delegate.removeListener(onRouterChanged);
    run();
  }

  delegate.addListener(onRouterChanged);
  return false;
}
