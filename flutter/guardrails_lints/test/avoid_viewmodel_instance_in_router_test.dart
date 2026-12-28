// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_viewmodel_instance_in_router.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidViewModelInstanceInRouterTest);
}

@reflectiveTest
class AvoidViewModelInstanceInRouterTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidViewModelInstanceInRouter();
    super.setUp();

    newFile('$testPackageLibPath/pages/home/home_view_model.dart', '''
class HomeViewModel {
  void load() {}
}

class HomePageCoordinator {}

class HomePage {
  final Object? viewModel;
  const HomePage({this.viewModel});
}

class ChangeNotifierProvider<T> {
  final T Function(Object context)? create;
  final T? value;
  final Object child;

  const ChangeNotifierProvider({required this.create, required this.child})
      : value = null;

  const ChangeNotifierProvider.value({required this.value, required this.child})
      : create = null;
}

class GoRoute {
  final String path;
  final Object Function(Object context) builder;

  const GoRoute({required this.path, required this.builder});
}

class BuildContext {}

extension ReadContext on BuildContext {
  T read<T>() => throw UnimplementedError();
  T watch<T>() => throw UnimplementedError();
  R select<T, R>(R Function(T) selector) => throw UnimplementedError();
}

abstract final class Provider {
  static T of<T>(BuildContext context) => throw UnimplementedError();
}
''');
  }

  Future<void> test_viewModelCreatedInsideCreateCallback_isValid() async {
    final file = newFile(
      '$testPackageLibPath/router/app_router.dart',
      '''
import 'package:test/pages/home/home_view_model.dart';

class AppRouter {
  final List<GoRoute> routes;

  const AppRouter._(this.routes);

  factory AppRouter() {
    return AppRouter._([
      GoRoute(
        path: '/home',
        builder: (context) => ChangeNotifierProvider(
          create: (_) => HomeViewModel()..load(),
          child: const HomePage(),
        ),
      ),
    ]);
  }
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void>
      test_viewModelFieldDirectBuilderInstantiationAndValueProvider_reportLint() async {
    final content = '''
import 'package:test/pages/home/home_view_model.dart';

class AppRouter {
  final HomeViewModel _homeViewModel;
  final HomePageCoordinator _coordinator;

  const AppRouter(this._homeViewModel, this._coordinator);

  List<GoRoute> buildRoutes() {
    final shared = HomePageCoordinator();
    assert(shared != _coordinator && _homeViewModel.hashCode >= 0);
    return [
      GoRoute(
        path: '/home',
        builder: (context) => HomePage(viewModel: HomeViewModel()),
      ),
      GoRoute(
        path: '/value',
        builder: (context) => ChangeNotifierProvider.value(
          value: HomeViewModel(),
          child: const HomePage(),
        ),
      ),
    ];
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/router/app_router.dart',
      content,
    );

    final firstDirectVm = content.indexOf('HomeViewModel()');
    final secondDirectVm = content.indexOf('HomeViewModel()', firstDirectVm + 1);

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('_homeViewModel;'),
        '_homeViewModel'.length,
        messageContainsAll: ["must not store ViewModel field '_homeViewModel'"],
      ),
      lint(
        content.indexOf('_coordinator;'),
        '_coordinator'.length,
        messageContainsAll: ["must not store ViewModel field '_coordinator'"],
      ),
      lint(
        content.indexOf('HomePageCoordinator()'),
        'HomePageCoordinator'.length,
        messageContainsAll: [
          "Do not instantiate 'HomePageCoordinator' directly in 'router/'",
        ],
      ),
      lint(
        firstDirectVm,
        'HomeViewModel'.length,
        messageContainsAll: [
          "Do not instantiate 'HomeViewModel' directly in 'router/'",
        ],
      ),
      lint(
        secondDirectVm,
        'HomeViewModel'.length,
        messageContainsAll: [
          "Do not instantiate 'HomeViewModel' directly in 'router/'",
        ],
      ),
    ]);
  }

  Future<void> test_contextReadAndValueProviderExistingVm_reportLint() async {
    final content = '''
import 'package:test/pages/home/home_view_model.dart';

class AppRouter {
  Object buildRoute(BuildContext context, HomeViewModel existing) {
    final fromRead = context.read<HomeViewModel>();
    final fromWatch = context.watch<HomeViewModel>();
    final fromProvider = Provider.of<HomeViewModel>(context);
    assert(fromRead == fromWatch && fromWatch == fromProvider);
    return ChangeNotifierProvider.value(
      value: existing,
      child: const HomePage(),
    );
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/router/app_router.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('context.read<HomeViewModel>()'),
        'context.read<HomeViewModel>()'.length,
        messageContainsAll: ["Do not read 'HomeViewModel' from context"],
      ),
      lint(
        content.indexOf('context.watch<HomeViewModel>()'),
        'context.watch<HomeViewModel>()'.length,
        messageContainsAll: ["Do not read 'HomeViewModel' from context"],
      ),
      lint(
        content.indexOf('Provider.of<HomeViewModel>(context)'),
        'Provider.of<HomeViewModel>(context)'.length,
        messageContainsAll: ["Do not read 'HomeViewModel' from context"],
      ),
      lint(
        content.indexOf('ChangeNotifierProvider.value'),
        'ChangeNotifierProvider.value'.length,
        messageContainsAll: [
          "Do not re-provide 'HomeViewModel' via 'ChangeNotifierProvider.value'",
        ],
      ),
    ]);
  }

  Future<void> test_outsideRouter_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/pages/home/home_host.dart',
      '''
import 'package:test/pages/home/home_view_model.dart';

class HomeHost {
  final HomeViewModel viewModel = HomeViewModel();
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
