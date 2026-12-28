## Utilities (`utils/`)

Dart utility namespaces (`abstract final class <Topic>Utils`), the shared `Result<T>` type (`utils/result.dart`), and lightweight lifecycle helpers. Follows `core/AGENTS.md` and `core/architecture/AGENTS.md`.

- **`utils/result.dart`:** Define `sealed class Result<T>` with `SuccessResult<T>` and `ErrorResult<T>` in a file named `result.dart` (required by the `require_result_return_type` lint).
- Prefer pure Dart (`void Function()` over Flutter's `VoidCallback`) so `domain/` can safely import the utility; keep Flutter-dependent helpers (e.g., `ScreenSizeUtils`) restricted to UI and out of barrels imported by `domain/`.

```dart
// utils/result.dart
sealed class Result<T> {
  const Result();
}

final class SuccessResult<T> extends Result<T> {
  final T value;

  const SuccessResult(this.value);
}

final class ErrorResult<T> extends Result<T> {
  final Exception error;

  const ErrorResult(this.error);
}
```

```dart
abstract final class DateTimeUtils {
  static String formatDateTime(DateTime date, {bool showTime = false}) {
    if (showTime) {
      return DateFormat('MMMM d, yyyy h:mm a').format(date);
    }
    return DateFormat('MMMM d, yyyy').format(date);
  }
}

class Debouncer {
  final Duration duration;
  Timer? _timer;

  Debouncer(this.duration);

  void run(void Function() action) {
    _timer?.cancel();
    _timer = Timer(duration, action);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }
}
```
