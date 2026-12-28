## Domain Models (`domain/models/`)

Pure, immutable Dart entities and enhanced enums. Follows `core/architecture/AGENTS.md`.

- Use `final` fields + `const` constructors; use `values.asNameMap()[rawValue]` for `tryParse` on domain enums.

```dart
class Foo {
  final String id;
  final String name;
  final double amount;
  final int availableCount;

  const Foo({
    required this.id,
    required this.name,
    required this.amount,
    required this.availableCount,
  });

  bool get isAvailable => availableCount > 0;
}

enum FooMode {
  standard(15.0),
  express(0.0);

  final double modifier;

  const FooMode(this.modifier);

  static FooMode? tryParse(String rawValue) =>
      values.asNameMap()[rawValue];
}
```
