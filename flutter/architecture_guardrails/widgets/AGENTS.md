## Widgets & UI Components (`widgets/`)

Reusable Flutter widgets (`widgets/`) and domain-scoped sub-widgets (`pages/<domain>/widgets/`). Follows `core/AGENTS.md` and `core/ui/AGENTS.md`.

### Flutter Widget State & Construction

- **`StatelessWidget` by default & `StatefulWidget` exceptions:** Keep business/workflow state in `*ViewModel`. Restrict `StatefulWidget` to Flutter lifecycle resources (`TextEditingController`, `FocusNode`, `GlobalKey<FormState>`, `ScrollController`, `AnimationController`, `TabController`, UI debounce `Timer`) or strictly ephemeral UI toggles (`_obscurePassword`, hover, accordion), isolated in a small private sub-widget so parent `*Page`s stay stateless whenever practical.
- **Visual child scope:** Purely visual child widgets (cards, list tiles, content subviews) may receive resolved domain models from their parent `*Page` — only `*Page`s, routes, and `*ViewModel`s are restricted to IDs.
- **`StatelessWidget` over `Widget _buildX(...)`:** Extract UI sections into `StatelessWidget` classes (`<domain>/widgets/` or small private widgets) rather than helper methods; map domain enums to labels/icons via exhaustive `switch` expressions in shared `extension ...Ui` helpers under `widgets/`.

### Flutter Layout, Accessibility & Hygiene

- **Responsive sizing:** Wrap dynamic-text or multi-column `Row` children in `Expanded`/`Flexible` (or `Wrap` for multi-line flow) to prevent horizontal overflow. Avoid fixed `height` on cards/tiles with dynamic text (grows with accessibility font scaling) — use `ConstrainedBox(constraints: const BoxConstraints(minHeight: ...))` (paired with `IntrinsicHeight` + `CrossAxisAlignment.stretch` when stretching a side thumbnail).
- **Accessibility & scoped `MouseRegion`:** Update `IconButton` tooltips dynamically for toggles (e.g., show/hide value). Wrap custom interactive targets (clickable images, selectable tiles) in `Semantics(button: true, selected: ..., label: ...)` and prefer `Material` + `InkWell` over bare `GestureDetector` for cursor/ripple/focus feedback. Scope `MouseRegion(cursor: SystemMouseCursors.click)` strictly to each individual interactive item — never an entire grid or list container with non-clickable gaps.
- **Flutter UI hygiene:** Simplify uniform/symmetric `EdgeInsets.fromLTRB(...)` to `EdgeInsets.all(...)` or `EdgeInsets.symmetric(...)`, reference assets via `AppAssets`, and use shared wrappers (e.g., `AppImage`) instead of mixing raw `Image.asset` / `Image.network`.

### Canonical Reference

```dart
// Shared UI mapper in widgets/: exhaustive switch on domain enum (never magic strings or ViewModel copy)
extension FooModeUi on FooMode {
  String get label => switch (this) {
    FooMode.standard => 'Standard',
    FooMode.express => 'Express',
  };
  IconData get icon => switch (this) {
    FooMode.standard => Icons.tune_outlined,
    FooMode.express => Icons.bolt_outlined,
  };
}

// Return the full widget per branch instead of duplicating conditions across label & onPressed
class _FooActionButton extends StatelessWidget {
  final bool hasPendingChanges;
  final FooMode mode;
  final VoidCallback onConfirmChanges;
  final VoidCallback onRunStandard;
  final VoidCallback onRunExpress;

  const _FooActionButton({
    required this.hasPendingChanges,
    required this.mode,
    required this.onConfirmChanges,
    required this.onRunStandard,
    required this.onRunExpress,
  });

  @override
  Widget build(BuildContext context) {
    if (hasPendingChanges) {
      return FilledButton(onPressed: onConfirmChanges, child: const Text('Confirm changes'));
    }
    return switch (mode) {
      FooMode.standard => FilledButton.icon(icon: Icon(mode.icon), onPressed: onRunStandard, label: Text(mode.label)),
      FooMode.express => OutlinedButton.icon(icon: Icon(mode.icon), onPressed: onRunExpress, label: Text(mode.label)),
    };
  }
}

// Valid StatefulWidget exception: private State, framework FormState key, controller + tear-offs
class _FooInputStep extends StatefulWidget {
  final GlobalKey<FormState> formKey;
  final ValueChanged<String> onLabelChanged;

  const _FooInputStep({required this.formKey, required this.onLabelChanged});

  @override
  State<_FooInputStep> createState() => _FooInputStepState();
}

class _FooInputStepState extends State<_FooInputStep> {
  final _labelController = TextEditingController();

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: widget.formKey,
    child: TextFormField(
      controller: _labelController,
      validator: _validateLabel,
      onChanged: widget.onLabelChanged,
    ),
  );

  String? _validateLabel(String? rawValue) =>
      (rawValue?.trim().isEmpty ?? true) ? 'Enter a value' : null;
}
```
