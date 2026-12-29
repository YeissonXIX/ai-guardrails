## Use Cases (`domain/use_cases/`)

Stateless Dart `*UseCase` classes with positional `final` repository interfaces, a `const` constructor, and a single `Future<Result<T>> run(...)` entry point. Follows `core/architecture/AGENTS.md`.

- **When to create & boundaries:** Create a `*UseCase` when a workflow requires **3+ sequential/dependent repository calls** (e.g., create entity → upload asset → update entity with partial-failure handling), coordinates **2+ repositories** with branching/rules between steps, or is reused across **2+ ViewModels**. Never create pass-through `*UseCase` wrappers for 1–2 direct repository calls — call repositories directly from the ViewModel instead. Delegate pure business logic to `domain/rules/` and never depend on another `*UseCase`.

```dart
class ProcessFooUseCase {
  final FooRepository _fooRepository;
  final BarRepository _barRepository;
  final BazRepository _bazRepository;

  const ProcessFooUseCase(
    this._fooRepository,
    this._barRepository,
    this._bazRepository,
  );

  Future<Result<Foo>> run(String fooId) async {
    final fooResult = await _fooRepository.getFooById(fooId);
    if (fooResult case ErrorResult(:final error)) return ErrorResult(error);
    final foo = (fooResult as SuccessResult<Foo>).value;

    final barResult = await _barRepository.getBarsForFoo(fooId);
    if (barResult case ErrorResult(:final error)) return ErrorResult(error);
    final bars = (barResult as SuccessResult<List<Bar>>).value;

    if (!FooRules(foo).canBeProcessed(bars)) {
      return ErrorResult(InvalidFooStateException());
    }

    final bazResult = await _bazRepository.commit(foo);
    if (bazResult case ErrorResult(:final error)) return ErrorResult(error);

    return _fooRepository.markAsCompleted(fooId);
  }
}
```
