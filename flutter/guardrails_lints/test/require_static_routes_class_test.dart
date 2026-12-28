// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_static_routes_class.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireStaticRoutesClassTest);
}

@reflectiveTest
class RequireStaticRoutesClassTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireStaticRoutesClass();
    super.setUp();
  }

  Future<void> test_dedicatedAbstractFinalRoutesClass_isValid() async {
    final file = newFile(
      '$testPackageLibPath/router/app_routes.dart',
      '''
abstract final class AppRoutes {
  static const String homeRoute = '/home';
  static const String productDetailsRoute = '/products/:productId';

  static String productDetailsPath(String productId) =>
      '/products/\$productId';
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_routesClassSharingFileWithRouter_reportsLint() async {
    final content = '''
abstract final class AppRoutes {
  static const String homeRoute = '/home';
}

class AppRouter {
  const AppRouter();
}
''';
    final file = newFile(
      '$testPackageLibPath/router/app_router.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('AppRoutes'),
        'AppRoutes'.length,
        messageContainsAll: ['must be declared in its own dedicated file'],
      ),
    ]);
  }

  Future<void> test_nonAbstractFinalAndNonStaticMembers_reportLint() async {
    final content = '''
class AppRoutes {
  static String mutableRoute = '/home';
  final String instanceRoute;

  AppRoutes(this.instanceRoute);

  String detailsPath(String id) => '/items/\$id';
}
''';
    final file = newFile(
      '$testPackageLibPath/router/app_routes.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('AppRoutes'),
        'AppRoutes'.length,
        messageContainsAll: ["must be declared as 'abstract final class'"],
      ),
      lint(
        content.indexOf('mutableRoute ='),
        'mutableRoute'.length,
        messageContainsAll: ["Static field 'mutableRoute'", "must be 'const'"],
      ),
      lint(
        content.indexOf('instanceRoute;'),
        'instanceRoute'.length,
        messageContainsAll: ["must not declare instance field 'instanceRoute'"],
      ),
      lint(
        content.indexOf('AppRoutes(this.instanceRoute);'),
        'AppRoutes(this.instanceRoute);'.length,
        messageContainsAll: ['must not declare public constructors'],
      ),
      lint(
        content.indexOf('detailsPath('),
        'detailsPath'.length,
        messageContainsAll: ["Method 'detailsPath'", "must be 'static'"],
      ),
    ]);
  }

  Future<void> test_outsideRouter_isIgnored() async {
    final file = newFile(
      '$testPackageLibPath/domain/models/delivery_routes.dart',
      '''
class DeliveryRoutes {
  final String name;

  const DeliveryRoutes(this.name);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
