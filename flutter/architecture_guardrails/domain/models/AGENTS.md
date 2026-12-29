## Domain Models (`domain/models/`)

Pure, immutable Dart entities and enhanced enums. Follows `core/AGENTS.md` and `core/architecture/AGENTS.md`.

- **Immutable entities & trivial invariants:** Use `final` fields and `const` generative constructors (no `fromJson`/`toJson`); when normalizing mutually exclusive or derived inputs (e.g., `Foo.fromBar(...)`), use a `factory` constructor so generative constructors stay `const`. Keep trivial 1–2 line single-model invariants (e.g., `availableCount > 0`) directly on the model.
- **Value equality with `Equatable`:** When a domain model needs value equality (`==` / `hashCode`), prefer extending `Equatable` (or `with EquatableMixin`) and overriding `List<Object?> get props` instead of hand-writing `operator ==` and `hashCode` boilerplate.
- **Pure domain enums:** Domain enums may hold domain constants, invariants, or `tryParse` (`values.asNameMap()[rawValue]`), but **never** user-facing UI labels, icons, or colors.
- **No formatting or `utils/` pass-through wrappers:** Never add display-formatting getters/methods (`formattedPrice`, `formatDate`, `formatPhone`) or static pass-through wrappers delegating to `utils/` on domain models. Call pure formatters in `utils/` directly from views (or `ui/helpers/` display extensions), and normalize outgoing transport values in `data/services/mappers/`.

```dart
import 'package:equatable/equatable.dart';

class Foo extends Equatable {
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

  @override
  List<Object?> get props => [id, name, amount, availableCount];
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
