## Utilities (`utils/`)

Dart utility namespaces (`abstract final class <Topic>Utils`), the shared `Result<T>` type (`utils/result.dart`), and lightweight lifecycle helpers. Follows `core/AGENTS.md` and `core/architecture/AGENTS.md`.

- **Stateless by default & lifecycle exception:** Default to stateless namespaces (`abstract final class <Topic>Utils`) for formatting, parsing, validation, and static lookup tables. Use an instantiable helper **only** when lightweight lifecycle state is inherent (e.g., `Debouncer` owning a `Timer`), and always expose an explicit cleanup method (`cancel()` / `dispose()`).
- **`utils/result.dart`:** Define `sealed class Result<T>` with `SuccessResult<T>` and `ErrorResult<T>` in a file named `result.dart` (required by the `require_result_return_type` lint).
- **`utils/command.dart`:** Define `Command<T>` (`Command0<T>`, `Command1<T, A>`) extending `ChangeNotifier` to wrap async `Future<Result<T>>` actions with `running`, `error`, `completed`, `result`, `clearResult()`, and double-execution guards (owned and disposed by `*ViewModel`).
- **Structured logging (`AppLogger`):** When adding app-wide diagnostics, expose a stateless `abstract final class AppLogger` backed by `dart:developer` `log(...)` guarded for debug mode (never raw `print()`), so services and startup code can emit structured errors with stack traces without external I/O dependencies.
- **Pure boundaries:** Zero dependencies on app layers (`domain/`, `data/`, `ui/`) or external I/O. Prefer pure Dart (`void Function()` over Flutter's `VoidCallback`) so `domain/` can safely import the utility; keep Flutter-dependent helpers (e.g., `command.dart`, `ScreenSizeUtils`) restricted to UI and out of barrels imported by `domain/`.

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
