## Domain Rules (`domain/rules/`)

Pure, synchronous, immutable Dart `*Rules` classes operating on `domain/models/`. Follows `core/AGENTS.md` and `core/architecture/AGENTS.md`.

- **When to create:** Only when logic spans **2+ domain models** (e.g., `Foo` + `Bar`), or involves **3+ business conditions/branches** or a multi-step calculation on a single model.
- **Business rules only — never object builders/factories:** Keep `*Rules` strictly focused on domain policies, eligibility/validation checks, and business calculations (e.g., *"apply discount to customers over 50"*, *"calculate second-half payroll tax"*, *"compute delivery fee and total"*). Never put object-assembly/builder methods (`buildOrder`, `createFoo`, `makeBar`) inside `*Rules` — construct domain models in `domain/models/` constructors/factories or in the caller (`*ViewModel` / `*UseCase`) using the values calculated by `*Rules`.
- **Constructor & method inputs:** Use `final` fields and `const` (or named normalizing) constructors; inject the primary model via constructor and pass secondary models/context values to methods.

```dart
class FooRules {
  final Foo _foo;

  const FooRules(this._foo);

  bool isEligible({
    required Bar bar,
    required DateTime currentDate,
  }) {
    if (!_foo.isAvailable || _foo.amount < 10.0) return false;
    return bar.isActive && _foo.expiresAt.isAfter(currentDate);
  }
}

class FooCalculationRules {
  final double _baseAmount;
  final bool _hasAmount;

  FooCalculationRules.fromBar(Bar bar)
    : _baseAmount = bar.subtotal,
      _hasAmount = true;

  FooCalculationRules.fromDirectFoo(Foo foo)
    : _baseAmount = foo.amount,
      _hasAmount = foo.hasAmount;

  bool get hasAmount => _hasAmount;
  double get baseAmount => _baseAmount;

  double calculateModifier(FooMode? mode) =>
      _hasAmount ? (mode?.modifier ?? 0.0) : 0.0;

  double calculateTotal(FooMode? mode) =>
      _baseAmount + calculateModifier(mode);
}
```
