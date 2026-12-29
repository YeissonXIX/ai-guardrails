## Configuration & Dependency Wiring (`config/`)

Flutter/Dart composition root. Follows `core/architecture/AGENTS.md`.

- **Manual DI & secret hygiene:** Assemble dependencies via manual constructor injection (never global service locators); never hardcode environment URLs in wiring or bundle secrets in committed assets.
- **Dart runtime config & wiring split:** Keep `AppEnvironment` in `app_environment.dart` (loaded via `--dart-define` / `--dart-define-from-file` / `String.fromEnvironment` or per-flavor entrypoints) and `AppDependencies` in `app_dependencies.dart`.
- **Async factory & router wiring:** Bootstrap async infrastructure (`SharedPreferences`, SQLite, etc.) once at startup in `static Future<AppDependencies> create(AppEnvironment environment)` returning a private `const AppDependencies._(...)`, create `AppDependencies` in `main.dart`, pass it into `router/`, wire global uncaught error logging (`FlutterError.onError`, `PlatformDispatcher.instance.onError`), and close owned resources in `dispose()`.

```dart
class AppEnvironment {
  final String backendBaseUrl;

  const AppEnvironment({required this.backendBaseUrl});

  factory AppEnvironment.fromDartDefines() => const AppEnvironment(
    backendBaseUrl: String.fromEnvironment('BACKEND_BASE_URL'),
  );
}

class AppDependencies {
  final FooRepository fooRepository;
  final Database _database;

  const AppDependencies._({
    required this.fooRepository,
    required Database database,
  }) : _database = database;

  static Future<AppDependencies> create(AppEnvironment environment) async {
    final database = await openAppDatabase();
    final fooService = FooService(
      ApiClient(baseUrl: environment.backendBaseUrl),
    );
    return AppDependencies._(
      fooRepository: FooRepositoryRemote(fooService),
      database: database,
    );
  }

  Future<void> dispose() => _database.close();
}
```
