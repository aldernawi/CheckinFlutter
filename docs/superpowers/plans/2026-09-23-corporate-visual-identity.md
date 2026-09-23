# Corporate Visual Identity Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Apply the approved blue/navy/gold corporate palette consistently and add tested external profile support links.

**Architecture:** Put all color decisions in `AppColors` and expose them through a Material 3 `AppTheme`. Replace presentation-layer raw colors with semantic palette values while preserving semantic status colors. Keep URL construction and external launching in a small reusable service.

**Tech Stack:** Flutter, Material 3, Riverpod, url_launcher, flutter_test.

**Spec:** `docs/superpowers/specs/2026-09-23-corporate-visual-identity-design.md`

## Global Constraints

- Keep existing navigation, APIs, validation, persistence, layout, and RTL behaviour.
- Use `#0B478F` primary, `#07366F` navy, `#F5A800` gold, `#F6F8FB` background, and approved semantic status colors only through `AppColors`.
- Use `LaunchMode.externalApplication`; failed launches show Arabic feedback.

## Review Focus

- A failed external launch must not silently fail or invoke an account deletion API.
- Gold must not become the default primary button or navigation color.
- Error and success states must retain their semantic colors after migration.
- Every default text field must obtain its focused/error borders from the central theme.
- Existing white map overlays and transparent/shadow colors must remain readable.

### Task 1: Central palette and Material theme

**Files:**
- Create: `lib/core/theme/app_colors.dart`
- Modify: `lib/core/theme/app_theme.dart`
- Test: `test/core/theme/app_theme_test.dart`

- [ ] Write a failing test that asserts the primary scheme color, surface,
  navigation selected color, focused input border, and elevated button color.
- [ ] Run `flutter test test/core/theme/app_theme_test.dart` and observe failure
  because the palette/theme contract does not exist.
- [ ] Implement `AppColors` and component themes using the approved values.
- [ ] Re-run the theme test and then format the theme files.

### Task 2: External profile links

**Files:**
- Create: `lib/core/services/external_link_service.dart`
- Modify: `pubspec.yaml`, `lib/features/profile/presentation/profile_page.dart`
- Test: `test/core/services/external_link_service_test.dart`

- [ ] Write a failing test for the three exact `Uri` values and for a failed
  launcher result returning false without throwing.
- [ ] Run `flutter test test/core/services/external_link_service_test.dart` and
  observe failure because the service does not exist.
- [ ] Add `url_launcher`, implement the service with external mode, and insert
  the support/privacy section before logout with Arabic snackbar feedback.
- [ ] Run the service test and format changed files.

### Task 3: Palette migration

**Files:**
- Modify: every `lib/**/presentation/*.dart` and shared widget containing raw
  application color values.
- Test: `test/core/theme/palette_usage_test.dart`

- [ ] Write a failing scan-based regression test that forbids legacy red and
  raw hex palette declarations in presentation/shared Dart files.
- [ ] Run it and observe the existing raw color references fail.
- [ ] Replace raw palette values with `AppColors` semantic tokens; retain only
  white/transparent and map-rendering alpha values where necessary.
- [ ] Run formatter and the palette test.

### Task 4: Whole-app verification

**Files:**
- Modify: `test/widget_test.dart` only if theme initialization requires it.

- [ ] Run `flutter pub get`, `dart format lib test`, `flutter analyze`, and
  `flutter test`.
- [ ] Inspect `rg` output for raw palette hex values and verify the only
  remaining values are central palette declarations or approved transparent /
  white map rendering values.
- [ ] Run `git diff --check` before commit.

