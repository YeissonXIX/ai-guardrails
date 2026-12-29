## Services (`data/services/`)

Stateless Dart wrappers around external data sources with a many-to-many relationship to repositories. Follows `core/architecture/AGENTS.md`.

- **Stateless & isolated:** Keep services free of business logic and caching; never depend on another `*Service` (share only low-level clients such as an HTTP client or DB handle).
- **DTO-only boundary & `Result` wrapping:** Accept `*Request` DTOs or primitives for writes, never accept or return `domain/models/`, and catch `on Exception catch (exception, stackTrace)` returning `Future<Result<*Response>>` (or `Stream<Result<...>>`) using `SuccessResult` / `ErrorResult`.
- **Log caught failures with context:** In `catch` blocks, log the operation name, error, and `stackTrace` via `AppLogger.error(...)` before returning `ErrorResult` so failures are never swallowed silently — never log passwords, tokens, API keys, or sensitive PII.

```dart
class FooService {
  final HttpClient _httpClient;

  const FooService(this._httpClient);

  Future<Result<List<FooResponse>>> getFoos() async {
    try {
      final rawFoos = await _httpClient.getList('/foos');
      return SuccessResult(
        rawFoos.map(FooResponse.fromJson).toList(),
      );
    } on Exception catch (exception, stackTrace) {
      AppLogger.error(
        'Failed to load foos',
        error: exception,
        stackTrace: stackTrace,
      );
      return ErrorResult(exception);
    }
  }

  Future<Result<FooResponse>> createFoo(
    CreateFooRequest fooRequest,
  ) async {
    try {
      final rawFoo = await _httpClient.post('/foos', body: fooRequest.toJson());
      return SuccessResult(FooResponse.fromJson(rawFoo));
    } on Exception catch (exception, stackTrace) {
      AppLogger.error(
        'Failed to create foo',
        error: exception,
        stackTrace: stackTrace,
      );
      return ErrorResult(exception);
    }
  }
}
```
