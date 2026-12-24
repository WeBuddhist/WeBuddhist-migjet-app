---
name: migjet-map
description: Refreshes the mind map of the Migjet app from its code. Use after a feature is released, when a feature switch changes, or when someone asks for the app map, the mind map, what screens exist or what is switched on.
---

# The Migjet mind map

A private claude.ai artifact showing every tab, screen and feature, and what is on or off. Its link is in the workspace's `../CLAUDE.md`.

1. Generate the raw map from the code, in a temporary folder:
   ```sh
   gh repo clone WeBuddhist/WeBuddhist-user-flow <tmp>/user-flow -- --depth 1
   cd <tmp>/user-flow/tool && dart pub get && cd ..
   dart run tool/bin/flow_map.dart --lib <this repo>/lib     # writes map/flow.json
   ```
   Don't push the result: that repo's map is the mother app's.
2. Compare with the page: new or removed screens in `flow.json`, tabs in `lib/features/home/presentation/screens/main_navigation_screen.dart`, and switches in `brand/migjet/brand.json`.
3. Read the live page with `read_artifact`, then change only what differs with `edit_version`. Update the date and commit shown on it.
4. Every screen on the map must exist in the code, and every on/off mark must match `brand.json`. No user stories, names or backend internals.
