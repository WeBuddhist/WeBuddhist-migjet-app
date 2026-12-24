---
name: migjet-flutter
description: This app's own Flutter rules - architecture, state, brand values, translations, Tibetan text, screen states and the UI checklist. Use whenever writing, changing or reviewing Dart code or a screen in the Migjet or WeBuddhist app, alongside any general Flutter or design skill. Where they differ, this one wins.
---

# Building in this app

## Before you write
1. Read `lib/features/<feature>/doc/README.md` for every feature you touch, and the shared conventions in `lib/features/doc/README.md`.
2. Look for something to reuse: `lib/core/widgets/`, `lib/core/widgets/skeletons/`, then the nearest similar screen. Match it.
3. Make the smallest change that does the job. No new package without asking.

## Structure
- `presentation/` (screens, widgets, providers) → `domain/` (entities, repository interfaces, use cases) → `data/` (datasources, models, repositories). Map models to entities in the repository.
- State is **Riverpod**. Side effects go in `ref.listen`, not `build`.
- Routes are **go_router**, in `lib/core/config/router/`. A link into a switched-off feature opens Home.
- Network is **Dio** through `dioProvider`, never the `http` package. Failures are `Either<Failure, T>` where the feature already does that.
- Guests: gate protected actions with `LoginDrawer`.

General Flutter skills may suggest other packages or folders. Keep this app's.

## Look
- Colours, corner radii, text sizes and fonts come from the theme, `AppColors` and `Brand`, which read `brand/<app>/brand.json`. No literal colours, font names or sizes in a screen. The look will change by editing that file, so anything hard-coded will be left behind.
- Never write the app's name in code. Use `Brand.displayName`.
- Light and dark theme both.
- Tibetan needs its own font, more line height, and room: don't clip, don't force one line, don't use letter spacing. See `lib/core/theme/FONT_SYSTEM_GUIDE.md`.

## Words
- Every visible string is `context.l10n.<key>`. Add keys as `docs/tolgee.md` says, and don't reword existing keys: other apps share them.
- Short, plain words. Our users include elders and people new to apps.

## Every screen
- [ ] Loading (skeleton), empty, error with retry, and offline all look intended
- [ ] Works on a small, cheap Android phone and with large system text; nothing overflows
- [ ] Tap targets at least 48 × 48, with labels for screen readers
- [ ] Contrast readable outdoors, in both themes
- [ ] The main thing to do is obvious without reading
- [ ] Back works; nothing typed is lost
- [ ] Tibetan and the longest translation fit
- [ ] With the switch off, no way in is left and nothing leaves a gap

## Tests
Widget tests for each state and the main action, unit tests for logic, and one with the switch off. Copy the style of `test/features/<feature>/`. Run the tests for the files you touched while working, and the full set at Review.

## Finish
Behaviour changed: update that feature's `doc/README.md` in the same branch.
