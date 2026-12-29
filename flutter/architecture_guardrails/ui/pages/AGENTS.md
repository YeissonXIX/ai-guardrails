## Pages & ViewModels (`ui/pages/`)

Flutter route-level screens (`*Page`) paired with route-scoped `ChangeNotifier` state holders (`*ViewModel`). Follows `core/ui/AGENTS.md`, `ui/widgets/AGENTS.md`, `ui/helpers/AGENTS.md`, and `router/AGENTS.md`.

- **Command pattern for async actions (`utils/command.dart`):** Prefer wrapping distinct async `*ViewModel` operations that need loading, error, completion, or double-tap state (loading, submitting, saving, deleting) in `late final Command0<T>` / `Command1<T, A>` backed by private `Future<Result<T>>` methods to eliminate manual `_isLoading`/`_hasError`/`_isSubmitting` boilerplate. Do **not** force artificial commands when an operation does not need its own `running`/`error`/`completed` state — for filter, sort, or pagination actions (`clearFilters`, `selectCategory`, `goToPage`), keep them as synchronous `void` methods that update state and call `loadCommand.execute()`. Listen to commands directly with `ListenableBuilder(listenable: viewModel.*Command, ...)`, or forward `..addListener(notifyListeners)` when Views read `viewModel.*Command.running`/`.error` via `context.watch`/`context.select`; always clean them up (`removeListener` + `dispose()`) in `dispose()`.
- **Minimal getters on `*ViewModel` (no redundant pass-through aliases):** Use public getters strictly to shield mutable private fields from UI mutation (`bool get showError => _showError;`), expose computed domain values (`total`), or flatten deep property chains of **3+ levels** (e.g. `String get addressName => _city.address.name;`). Never add pass-through alias getters over already-public read-only properties or 2-level chains (e.g. `bool get isInitializing => initializeCommand.running;` or `Address get address => city.address;`) — read `viewModel.initializeCommand.running` or `viewModel.city.address` directly in the View.
- **Formatting & display mapping in Views:** Keep `*ViewModel`s free of display copy, icons, colors, and formatted strings — format values directly in `*Page`/sub-widgets using pure `utils/` formatters (currency, dates, phone numbers) and `ui/helpers/` display extensions (e.g. `mode.label`, `NumberUtils.format(total)`).
- **Dart/Flutter state wiring:** Initialize shared reactive state from `repository.current`, subscribe to `repository.stream`, and cancel `StreamSubscription`s in `dispose()`. Keep ViewModels on `package:flutter/foundation.dart` (`ChangeNotifier`) only.
- **Scoped `select` / `watch` / `read`:** Use `context.select` for narrow slices (`bool`, Dart record) to avoid unnecessary rebuilds, `context.watch` for broad ViewModel state, and `context.read` inside callbacks (always check `if (!context.mounted) return;` after `await` before using `context`).
- **Provider access over prop-drilling (`ui/pages/<domain>/`):** Per Preserve Whole Object (`core/AGENTS.md`), when a feature-scoped sub-widget or step would unpack **4+ fields/callbacks** from the same route-scoped `*ViewModel`, read `context.watch`/`context.select`/`context.read<*ViewModel>()` inside that child and pass only non-DI inputs (e.g., `GlobalKey<FormState>`, item IDs/indices); keep shared widgets in `ui/widgets/` strictly prop-driven.
- **Null-safe Dart forms/flows:** Guard nullable `FormState` and ViewModel state with local null checks (`final formState = _formKey.currentState; if (formState == null || !formState.validate()) return;`) or pattern matching (`if (errorKind case final kind?)`); `GlobalKey<FormState>` may be passed to a private-state form child.
- **Single bottom inset:** Apply the bottom system inset once — standard screens rely on `SafeArea` alone (no extra `MediaQuery.paddingOf(context).bottom` padding); for full-bleed sticky bottom bars behind the home indicator, use `SafeArea(bottom: false)` on the body and apply `MediaQuery.paddingOf(context).bottom` only inside the bottom bar.

### Canonical Reference

```text
ui/pages/foo/
├── foo_page.dart       # ViewModel coordination & top-level layout
├── foo_view_model.dart # route-scoped ChangeNotifier
└── widgets/            # domain-scoped section & card widgets
```

```dart
class FooDetailsViewModel extends ChangeNotifier {
  final FooRepository _fooRepository;
  final BarRepository _barRepository;
  late final StreamSubscription<Bar> _barSubscription;
  late final Command1<void, String> loadFooCommand;
  late final Command0<void> submitFooCommand;
  Foo? _foo;
  Bar _bar;
  FooMode? _mode;

  FooDetailsViewModel(this._fooRepository, BarRepository barRepository)
    : _barRepository = barRepository,
      _bar = barRepository.current {
    loadFooCommand = Command1<void, String>(_loadFoo)
      ..addListener(notifyListeners);
    submitFooCommand = Command0<void>(_submitFoo)
      ..addListener(notifyListeners);
    _barSubscription = _barRepository.stream.listen((updatedBar) {
      _bar = updatedBar;
      notifyListeners();
    });
  }

  Foo? get foo => _foo;
  FooMode? get mode => _mode;
  double get total => FooCalculationRules.fromBar(_bar).calculateTotal(_mode);

  Future<Result<void>> _loadFoo(String fooId) async {
    switch (await _fooRepository.getById(fooId)) {
      case SuccessResult(:final value):
        _foo = value;
        return const SuccessResult(null);
      case ErrorResult(:final error):
        return ErrorResult(error);
    }
  }

  Future<Result<void>> _submitFoo() async {
    final createResult = await _fooRepository.createFoo(
      Foo.fromBar(_bar, mode: _mode),
    );
    if (createResult case ErrorResult(:final error)) {
      return ErrorResult(error);
    }
    return _barRepository.clear();
  }

  @override
  void dispose() {
    loadFooCommand.removeListener(notifyListeners);
    loadFooCommand.dispose();
    submitFooCommand.removeListener(notifyListeners);
    submitFooCommand.dispose();
    _barSubscription.cancel();
    super.dispose();
  }
}

class FooDetailsPage extends StatelessWidget {
  const FooDetailsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FooDetailsViewModel>();
    if (viewModel.loadFooCommand.running) return const _LoadingView();
    if (viewModel.loadFooCommand.error) return const _ErrorView();
    if (viewModel.foo case final foo?) {
      return _FooDetailsContent(foo: foo, footer: const _FooSummaryAction());
    }
    return const _FooNotFoundView();
  }
}

class _FooSummaryAction extends StatelessWidget {
  const _FooSummaryAction();

  @override
  Widget build(BuildContext context) {
    final (mode, total, isSubmitting) = context
        .select<FooDetailsViewModel, (FooMode?, double, bool)>(
          (viewModel) => (
            viewModel.mode,
            viewModel.total,
            viewModel.submitFooCommand.running,
          ),
        );
    if (mode == null) return const SizedBox.shrink();
    return FilledButton(
      onPressed: isSubmitting ? null : () => _confirmFoo(context),
      child: Text('${mode.label} · ${NumberUtils.format(total)}'),
    );
  }

  Future<void> _confirmFoo(BuildContext context) async {
    final command = context.read<FooDetailsViewModel>().submitFooCommand;
    await command.execute();
    if (!context.mounted) return;
    if (command.completed) context.go(AppRoutes.fooSuccessRoute);
  }
}
```
