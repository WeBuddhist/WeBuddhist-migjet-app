# Migjet design

The look isn't final. This file says where each value lives and doesn't copy any, so a change to the brand file is a change everywhere.

## Colors
`BRAND_COLOR_*` in `brand/migjet/brand.json`, used through the theme and `lib/core/theme/app_colors.dart`. Primary is for the main action and the selected state only. Design light and dark.

## Typography
`BRAND_FONT_UI` for the interface, `BRAND_FONT_CONTENT` for reading, sizes from `BRAND_TEXT_SIZE_*`. Tibetan, Chinese and Devanagari use the app's own fonts: `lib/core/theme/FONT_SYSTEM_GUIDE.md`.

## Shapes
Corner radii from `BRAND_RADIUS_CARD`, `_BUTTON`, `_INPUT` and `_CHIP`.

## Components
Reuse `lib/core/widgets/` and its `skeletons/` before making anything new. Follow the nearest similar screen.

## Do's and Don'ts
- Do read the current values from `brand.json` when making a mock-up.
- Don't write a colour, font name or text size in a screen.
- Don't restyle existing screens while adding a feature.
