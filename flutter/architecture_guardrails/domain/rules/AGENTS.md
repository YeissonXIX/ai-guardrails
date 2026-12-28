## Domain Rules (`domain/rules/`)

Pure, synchronous Dart `*Rules` classes with `final` fields and `const` (or named normalizing) constructors. Follows `core/AGENTS.md` and `core/architecture/AGENTS.md`.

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
