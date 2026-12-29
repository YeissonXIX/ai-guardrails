## Repositories (`data/repositories/`)

Concrete Dart SSOT implementations of `domain/repositories/` (`class FooRepositoryRemote implements FooRepository`). Follows `core/architecture/AGENTS.md`.

- **SSOT & isolation:** Combine one or more `*Service` dependencies using mappers, own data-layer concerns (caching, refresh/retry, synchronization), expose only `domain/models/` wrapped in `Result`, and never depend on other repositories.
- **Shared reactive state in Dart:** When multiple consumers share reactive domain state, instantiate the repository once in `config/` and expose a synchronous getter (`T get current`) paired with `StreamController<T>.broadcast()` (`Stream<T> get stream`) — broadcast streams do not replay the latest value to new subscribers. Update memory and emit on mutations (guard `_controller.add(...)` with `if (!_controller.isClosed)`) and close it in `dispose()`.

```dart
class FooRepositoryRemote implements FooRepository {
  final FooService _fooService;
  final BarService _barService;

  const FooRepositoryRemote(this._fooService, this._barService);

  @override
  Future<Result<List<Foo>>> getFoos() async {
    return switch ((
      await _fooService.getFoos(),
      await _barService.getBars(),
    )) {
      (SuccessResult(value: final fooResponses), SuccessResult(value: final barResponses)) =>
        SuccessResult(
          fooResponses
              .map((fooResponse) => fooResponse.toModel(barResponses))
              .toList(),
        ),
      (ErrorResult(:final error), _) || (_, ErrorResult(:final error)) =>
        ErrorResult(error),
    };
  }

  @override
  Future<Result<Foo>> createFoo(Foo foo) async {
    return switch (await _fooService.createFoo(foo.toCreateRequest())) {
      SuccessResult(:final value) => SuccessResult(value.toModel()),
      ErrorResult(:final error) => ErrorResult(error),
    };
  }
}

// Shared reactive state (SSOT with synchronous snapshot + broadcast stream):
class BarRepositoryRemote implements BarRepository {
  final BarService _barService;
  final _barController = StreamController<Bar>.broadcast();
  Bar _currentBar = Bar.empty;

  BarRepositoryRemote(this._barService);

  @override
  Bar get current => _currentBar;

  @override
  Stream<Bar> get stream => _barController.stream;

  @override
  Future<Result<Bar>> addFoo(Foo foo) async {
    final updatedBar = _currentBar.withAddedFoo(foo);
    _currentBar = updatedBar;
    if (!_barController.isClosed) _barController.add(updatedBar);
    return switch (await _barService.saveBar(updatedBar.toUpdateRequest())) {
      SuccessResult() => SuccessResult(updatedBar),
      ErrorResult(:final error) => ErrorResult(error),
    };
  }

  @override
  void dispose() => _barController.close();
}
```
