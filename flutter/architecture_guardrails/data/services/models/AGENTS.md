## Service Models (`data/services/models/`)

Dart DTO contracts (`*Response` / `*Request`) kept strictly separate from `domain/models/`. Follows `core/architecture/AGENTS.md`.

- **`*Response`:** `final` fields, `const` default constructor, and `factory XResponse.fromJson(Map<String, dynamic> json)`.
- **`*Request`:** action-named (`Create*Request`, `Update*Request`), `final` fields, `const` default constructor, and `Map<String, dynamic> toJson()`.

```dart
class FooResponse {
  final String name;
  final int count;

  const FooResponse({required this.name, required this.count});

  factory FooResponse.fromJson(Map<String, dynamic> json) {
    return FooResponse(
      name: json['name'] as String,
      count: (json['count'] as num).toInt(),
    );
  }
}

class CreateFooRequest {
  final String name;
  final int count;

  const CreateFooRequest({required this.name, required this.count});

  Map<String, dynamic> toJson() => {'name': name, 'count': count};
}
```
