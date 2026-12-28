## Repository Interfaces (`domain/repositories/`)

Pure Dart `abstract interface class <Domain>Repository` contracts returning `Result<T>` (plus optional `T get current`, `Stream<T> get stream`, and `void dispose()` / `Future<void> dispose()` for shared reactive state). Follows `core/architecture/AGENTS.md`.

```dart
abstract interface class FooRepository {
  Future<Result<List<Foo>>> getFoos();

  Future<Result<Foo>> createFoo(Foo foo);
}
```
