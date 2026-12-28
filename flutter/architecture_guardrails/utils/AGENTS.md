## Utilities (`core/utils/`)

Dart utility namespaces (`abstract final class <Topic>Utils`) and lightweight lifecycle helpers. Follows `core/architecture/AGENTS.md`.

- Prefer pure Dart (`void Function()` over Flutter's `VoidCallback`) so `domain/` can safely import the utility; keep Flutter-dependent helpers (e.g., `ScreenSizeUtils`) restricted to UI and out of barrels imported by `domain/`.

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
