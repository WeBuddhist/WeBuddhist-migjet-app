import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/brand/brand_logo.dart';
import 'package:flutter_pecha/core/config/router/app_routes.dart';
import 'package:flutter_pecha/core/config/router/pending_route_provider.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/providers/simple_mode_providers.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The first page: Simple or Normal. Usually a helper answers it, once.
/// Each choice shows a small picture of its Home.
class ChooseHomeScreen extends ConsumerWidget {
  const ChooseHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(simpleHomeProvider).valueOrNull;
    if (home == null) return const Scaffold();
    final brightness = Theme.of(context).brightness;
    final l10n = AppLocalizations.of(context)!;
    final ink = home.ink(brightness);
    final language = Localizations.localeOf(context).languageCode;
    final notifier = ref.read(homeModeProvider.notifier);

    // A link opened before the choice can leave copies of this page on top
    // of each other. Going to it again leaves one, and the router's redirect
    // then leads on from there.
    void choose(VoidCallback save) {
      save();
      context.go(AppRoutes.chooseHome);
    }

    final main = home.bricks.firstWhere((b) => b.dates == null);

    Widget name(String text, double size, Color color) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        style: simpleTextStyle(language, size, color),
      ),
    );

    return Scaffold(
      backgroundColor: home.page(brightness),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const BrandLogo(width: 84, height: 84),
                  const SizedBox(width: 16),
                  Flexible(child: name(l10n.home_mode_choose, 28, ink)),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                flex: 5,
                child: _Choice(
                  color: main.background,
                  onPressed: () {
                    // Simple opens no links, so none waits for a later login.
                    ref.read(pendingRouteProvider.notifier).state = null;
                    choose(notifier.chooseSimple);
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: _SimplePicture(home: home)),
                      const SizedBox(height: 12),
                      name(l10n.home_mode_simple, 38, main.ink),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                flex: 2,
                child: _Choice(
                  color: Colors.transparent,
                  border: ink,
                  onPressed: () => choose(notifier.chooseNormal),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: _NormalPicture(home: home)),
                      const SizedBox(width: 20),
                      Flexible(child: name(l10n.home_mode_normal, 28, ink)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.color,
    required this.onPressed,
    required this.child,
    this.border,
  });

  final Color color;
  final Color? border;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final border = this.border;
    return Semantics(
      container: true,
      button: true,
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            side:
                border == null
                    ? BorderSide.none
                    : BorderSide(color: border, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(padding: const EdgeInsets.all(14), child: child),
          ),
        ),
      ),
    );
  }
}

class _Phone extends StatelessWidget {
  const _Phone({required this.home, required this.child});

  final SimpleHome home;
  final Widget child;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 0.58,
    child: FittedBox(
      child: Container(
        width: 116,
        height: 200,
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: home.pageLight,
          border: Border.all(color: home.inkLight, width: 5),
          borderRadius: BorderRadius.circular(18),
        ),
        child: child,
      ),
    ),
  );
}

Widget _block(Color color, {int flex = 1, double radius = 7}) => Expanded(
  flex: flex,
  child: Container(
    margin: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
    ),
  ),
);

/// A few large bricks, in the colours they have on Home.
class _SimplePicture extends StatelessWidget {
  const _SimplePicture({required this.home});

  final SimpleHome home;

  @override
  Widget build(BuildContext context) {
    final colors = [
      for (final brick in home.bricks)
        if (brick.dates == null) brick.background,
    ];
    return _Phone(
      home: home,
      child: Column(
        children: [
          for (final (i, color) in colors.take(2).indexed)
            Expanded(
              flex: i == 0 ? 4 : 3,
              child: Row(children: [_block(color)]),
            ),
          Expanded(
            flex: 3,
            child: Row(children: [for (final c in colors.skip(2)) _block(c)]),
          ),
        ],
      ),
    );
  }
}

/// Many small things.
class _NormalPicture extends StatelessWidget {
  const _NormalPicture({required this.home});

  final SimpleHome home;

  @override
  Widget build(BuildContext context) {
    final grey = home.inkLight.withValues(alpha: 0.4);
    return _Phone(
      home: home,
      child: Column(
        children: [
          Expanded(flex: 3, child: Row(children: [_block(grey)])),
          for (var row = 0; row < 4; row++)
            Expanded(
              child: Row(children: [_block(grey), _block(grey, flex: 3)]),
            ),
          Expanded(
            child: Row(
              children: [for (var i = 0; i < 4; i++) _block(grey, radius: 20)],
            ),
          ),
        ],
      ),
    );
  }
}
