# Starry UI

Shared Flutter design-system package for the Starry product family.

## Boundary

- Owns the public `Starry*` widget library and the `StarryTokens` theme
  extension family, including application-specific extensions.
- The host uses a `path: ../starry_ui` development dependency and fixes the
  package revision for distribution.
- One-way dependency: this package must never import `package:starry/`.
- The public entrypoint is `lib/starry_ui.dart`; implementation lives below
  `lib/src/`. A lack of host calls alone does not justify removing a public API.

## Conventions and verification

Follow `AGENTS.md` and the design-system guide `DESIGN_SYSTEM.md`. Colors,
spacing, radius, motion and opacity come from tokens. Public widgets require
representative Widgetbook usage and tests; the preview is a development surface
and is not a product package. Widgetbook tooling is a development dependency.
Use `flutter test` and the applicable local analyzer, browser and pinned host
golden checks before changing a shared widget contract.

The current source, exports and test results are authoritative. Historical
formatting counts, usage counts and migration observations are private evidence,
not ongoing acceptance claims. Preserve current specifications under
`openspec/specs/`; private OpenSpec process history is separate.
