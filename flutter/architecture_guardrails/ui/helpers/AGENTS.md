## UI Helpers (`ui/helpers/`)

Reusable presentation utilities shared across UI screens and widgets that depend on domain models and/or Flutter UI (`ui/helpers/`). Follows `core/AGENTS.md` and `core/ui/AGENTS.md`.

- **Reuse threshold (create only when shared across 2+ pages):** Create a file in `ui/helpers/` **only** when that presentation logic or display mapper is used in **more than one page** (or clearly reused across screens). In most cases, keep single-page display mappings and UI helpers private inside the file where they are needed, and extract to `ui/helpers/` only when reuse across pages is actually required.
- **When to use `ui/helpers/` vs `utils/` vs `ui/widgets/`:**
  - Put **pure, domain-agnostic** utilities (currency, dates, `Result<T>`, parsing) in `utils/`.
  - Put **visual UI components** (`StatelessWidget` / `StatefulWidget`) in `ui/widgets/`.
  - Put **reusable UI/presentation helpers** that know about `domain/models/` or Flutter UI (display extensions, copy/icon/color mappers, UI formatters, toast/dialog/sheet helpers) in `ui/helpers/`.
- **Extensions and helper classes:** Both named Dart `extension`s (`extension FooModeDisplay on FooMode`) and reusable helper classes (`abstract final class <Topic>Helper`) belong here.
- **One focused file per concept:** Name files after the domain model or concrete UI responsibility (`foo_mode_display.dart`, `order_summary_helper.dart`, `toast_helper.dart`) — never dump unrelated helpers into a generic catch-all file (e.g., `app_domain_ui.dart`).
- **Strict UI boundaries:** May import `domain/models/`, `theme/`, `utils/`, and Flutter UI (`package:flutter/material.dart`). Never import `data/`, `services/`, `mappers/`, or `config/`; never return `Widget`s from helper methods (build reusable visual components as `StatelessWidget` classes in `ui/widgets/`); never hardcode raw hex colors or ad-hoc `TextStyle`s (use `theme/` tokens).

### Canonical Reference

```dart
// ui/helpers/foo_mode_display.dart — exhaustive switch on a domain enum (never copy in models/ViewModels)
extension FooModeDisplay on FooMode {
  String get label => switch (this) {
    FooMode.standard => 'Standard',
    FooMode.express => 'Express',
  };

  IconData get icon => switch (this) {
    FooMode.standard => Icons.tune_outlined,
    FooMode.express => Icons.bolt_outlined,
  };
}

// ui/helpers/foo_feedback_helper.dart — reusable UI helper class using theme tokens
abstract final class FooFeedbackHelper {
  static void showSavedMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: context.semanticColors.success,
      ),
    );
  }
}
```
