## Routing (`router/`)

Flutter `go_router` wiring bridging `AppDependencies` from `config/` to page-scoped ViewModels. Follows `core/ui/AGENTS.md`.

- **`app_routes.dart` / `app_router.dart` & Provider scoping:** Keep `AppRoutes` constants and `Uri.encodeComponent` path builders in `app_routes.dart`, build `GoRouter` from `AppDependencies` in `app_router.dart`, and wrap each page in `ChangeNotifierProvider(create: (_) => *ViewModel(...), child: const *Page())`.
- **`GoRouter` patterns:** Place route-specific checks in that `GoRoute`'s `redirect`, treat `navigationShell.currentIndex` as the source of truth in `StatefulShellRoute.indexedStack`, and model parent-child stacks with nested `GoRoute.routes` (single `context.go(AppRoutes.*)` rather than `context.go` + `context.push`).
- **Guard route `context.pop()` with `context.canPop()`:** For route back navigation, never call `context.pop()` unconditionally (throws `GoError` on deep link or browser reload with an empty back stack). Use `if (context.canPop()) context.pop(); else context.go(AppRoutes.homeRoute);` inside an extracted handler (`_handleBack`) or shared header; dialogs and bottom sheets may `pop()` directly.

```dart
// router/app_routes.dart
abstract final class AppRoutes {
  static const String homeRoute = '/home';
  static const String fooDetailsRoute = '/foos/:fooId';

  static String fooDetailsPath(String fooId) =>
      '/foos/${Uri.encodeComponent(fooId)}';
}
```

```dart
// router/app_router.dart
class AppRouter {
  final GoRouter router;

  const AppRouter._(this.router);

  factory AppRouter(AppDependencies dependencies) {
    return AppRouter._(
      GoRouter(
        initialLocation: AppRoutes.homeRoute,
        routes: [
          GoRoute(
            path: AppRoutes.fooDetailsRoute,
            redirect: (context, routeState) => _requireAccess(dependencies),
            builder: (context, routeState) {
              final fooId = routeState.pathParameters['fooId'] ?? '';
              return ChangeNotifierProvider(
                create: (_) => FooDetailsViewModel(
                  dependencies.fooRepository,
                  dependencies.barRepository,
                )..loadFooCommand.execute(fooId),
                child: const FooDetailsPage(),
              );
            },
          ),
        ],
      ),
    );
  }

  static Future<String?> _requireAccess(AppDependencies dependencies) async {
    final sessionResult = await dependencies.sessionRepository.hasSession();
    return sessionResult is SuccessResult<bool> && sessionResult.value
        ? null
        : AppRoutes.homeRoute;
  }
}
```
