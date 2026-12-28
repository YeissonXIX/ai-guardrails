## Services (`data/services/`)

Stateless Dart wrappers around external data sources. Follows `core/architecture/AGENTS.md`.

- Catch `on Exception catch (exception)` and return `Future<Result<*Response>>` (or `Stream<Result<...>>`) using `SuccessResult` / `ErrorResult`.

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
    } on Exception catch (exception) {
      return ErrorResult(exception);
    }
  }

  Future<Result<FooResponse>> createFoo(
    CreateFooRequest fooRequest,
  ) async {
    try {
      final rawFoo = await _httpClient.post('/foos', body: fooRequest.toJson());
      return SuccessResult(FooResponse.fromJson(rawFoo));
    } on Exception catch (exception) {
      return ErrorResult(exception);
    }
  }
}
```
