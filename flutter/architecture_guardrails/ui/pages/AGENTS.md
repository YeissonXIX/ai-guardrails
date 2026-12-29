## Pages & ViewModels (`ui/pages/`)

Flutter route-level screens (`*Page`) paired with route-scoped `ChangeNotifier` state holders (`*ViewModel`). Follows `core/ui/AGENTS.md`, `ui/widgets/AGENTS.md`, `ui/helpers/AGENTS.md`, and `router/AGENTS.md`.

- **Dart/Flutter state wiring:** Initialize shared reactive state from `repository.current`, subscribe to `repository.stream`, and cancel `StreamSubscription`s in `dispose()`. Keep ViewModels on `package:flutter/foundation.dart` (`ChangeNotifier`) only.
- **Scoped `select` / `watch` / `read`:** Use `context.select` for narrow slices (`bool`, Dart record) to avoid unnecessary rebuilds, `context.watch` for broad ViewModel state, and `context.read` inside callbacks (always check `if (!context.mounted) return;` after `await` before using `context`).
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
  Foo? _foo;
  Bar _bar;
  FooMode? _mode;
  bool _isLoading = false;
  bool _hasError = false;

  FooDetailsViewModel(this._fooRepository, BarRepository barRepository)
    : _barRepository = barRepository, _bar = barRepository.current {
    _barSubscription = _barRepository.stream.listen((updatedBar) {
      _bar = updatedBar;
      notifyListeners();
    });
  }

  Foo? get foo => _foo;
  FooMode? get mode => _mode;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  double get total => FooCalculationRules.fromBar(_bar).calculateTotal(_mode);

  Future<void> loadFoo(String fooId) async {
    _isLoading = true;
    _hasError = false;
    notifyListeners();
    switch (await _fooRepository.getById(fooId)) {
      case SuccessResult(:final value): _foo = value;
      case ErrorResult(): _hasError = true;
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> submitFoo() async {
    final createResult = await _fooRepository.createFoo(
      Foo.fromBar(_bar, mode: _mode),
    );
    if (createResult case ErrorResult()) return false;
    await _barRepository.clear();
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _barSubscription.cancel();
    super.dispose();
  }
}

class FooDetailsPage extends StatelessWidget {
  const FooDetailsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FooDetailsViewModel>();
    if (viewModel.isLoading) return const _LoadingView();
    if (viewModel.hasError) return const _ErrorView();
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
    final (mode, total) = context.select<FooDetailsViewModel, (FooMode?, double)>(
      (viewModel) => (viewModel.mode, viewModel.total),
    );
    if (mode == null) return const SizedBox.shrink();
    return FilledButton(
      onPressed: () => _confirmFoo(context),
      child: Text('${mode.label} · ${NumberUtils.format(total)}'),
    );
  }

  Future<void> _confirmFoo(BuildContext context) async {
    final submitted = await context.read<FooDetailsViewModel>().submitFoo();
    if (!context.mounted) return;
    if (submitted) context.go(AppRoutes.fooSuccessRoute);
  }
}
```
