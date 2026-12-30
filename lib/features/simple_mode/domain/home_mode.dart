import 'package:flutter_pecha/core/config/router/app_routes.dart';

/// Which Home this phone opens.
enum HomeMode {
  /// The saved choice isn't read yet.
  loading,

  /// Nobody has chosen on this phone.
  unset,

  /// A helper asked to choose again.
  choosing,
  simple,
  normal,
}

/// Where Simple mode sends [path], before the usual route guard.
///
/// `handled: false` leaves the path to the usual guard. Simple needs no
/// login, so its pages never reach that guard.
({bool handled, String? redirect}) simpleModeRedirect({
  required String path,
  required HomeMode mode,
  required bool isSignedIn,
  bool opensSpaceLink = false,
}) {
  final isSimplePage =
      path == AppRoutes.simpleHome ||
      path.startsWith('${AppRoutes.simpleHome}/');

  ({bool handled, String? redirect}) goTo(String target) => (
    handled: true,
    redirect: path == target ? null : target,
  );
  const leave = (handled: false, redirect: null);

  switch (mode) {
    case HomeMode.loading:
      return goTo(AppRoutes.splash);
    case HomeMode.choosing:
      return goTo(AppRoutes.chooseHome);
    case HomeMode.simple:
      return isSimplePage
          ? (handled: true, redirect: null)
          : goTo(AppRoutes.simpleHome);
    case HomeMode.unset when !isSignedIn && !opensSpaceLink:
      return goTo(AppRoutes.chooseHome);
    case HomeMode.unset || HomeMode.normal:
      return isSimplePage || path == AppRoutes.chooseHome
          ? goTo(AppRoutes.home)
          : leave;
  }
}
