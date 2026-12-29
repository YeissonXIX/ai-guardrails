## Mapper Extensions (`data/services/mappers/`)

Centralized Dart translation layer between `*Response`, `domain/models/`, and `*Request` using **named `extension`s** (never `*Mapper` classes) with private parsing helpers. Follows `core/architecture/AGENTS.md`.

- Incoming: `extension <Name>ResponseMapper on <Name>Response` exposing `toModel(...)`.
- Outgoing: `extension <Name>RequestMapper on <DomainModel>` exposing `toCreateRequest()` / `toUpdateRequest()`.

```dart
extension FooResponseMapper on FooResponse {
  Foo toModel() => Foo(name: name, count: count);
}

extension FooRequestMapper on Foo {
  CreateFooRequest toCreateRequest() =>
      CreateFooRequest(name: name, count: count);
}
```
