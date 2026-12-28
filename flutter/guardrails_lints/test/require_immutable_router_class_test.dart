// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_immutable_router_class.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireImmutableRouterClassTest);
}

@reflectiveTest
class RequireImmutableRouterClassTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireImmutableRouterClass();
    super.setUp();
  }

  Future<void> test_immutableRouterWithFactoryOrInitializer_isValid() async {
    final file = newFile(
      '$testPackageLibPath/router/app_router.dart',
      '''
class AppRouter {
  final String initialLocation;
  static const String defaultLocation = '/home';

  const AppRouter._(this.initialLocation);

  factory AppRouter() => const AppRouter._(defaultLocation);

  static String? checkGuard() => null;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_lateMutableStaticAndSetupMethod_reportLint() async {
    final content = '''
class AppRouter {
  static AppRouter? instance;
  late final String routerConfig;
  String? activeRoute;

  AppRouter();

  void setup() {
    routerConfig = '/home';
    activeRoute = '/home';
  }
}
''';
    final file = newFile(
      '$testPackageLibPath/router/app_router.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('instance;'),
        'instance'.length,
        messageContainsAll: ["Static field 'instance'", "must be 'const'"],
      ),
      lint(
        content.indexOf('routerConfig;'),
        'routerConfig'.length,
        messageContainsAll: ["Field 'routerConfig'", "must not use 'late'"],
      ),
      lint(
        content.indexOf('activeRoute;'),
        'activeRoute'.length,
        messageContainsAll: ["Field 'activeRoute'", "must be 'final'"],
      ),
      lint(
        content.indexOf('setup()'),
        'setup'.length,
        messageContainsAll: ["mutable setup method 'setup'"],
      ),
    ]);
  }

  Future<void> test_routesClassAndOutsideRouter_areIgnored() async {
    final routesFile = newFile(
      '$testPackageLibPath/router/app_routes.dart',
      '''
class AppRoutes {
  String route = '/home';
}
''',
    );
    final outsideFile = newFile(
      '$testPackageLibPath/pages/home_state.dart',
      '''
class HomeState {
  late final String title;
  void init() {
    title = 'Home';
  }
}
''',
    );

    await assertNoDiagnosticsInFile(routesFile.path);
    await assertNoDiagnosticsInFile(outsideFile.path);
  }
}
