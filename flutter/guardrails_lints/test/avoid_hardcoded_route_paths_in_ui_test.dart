// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_hardcoded_route_paths_in_ui.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidHardcodedRoutePathsInUiTest);
}

@reflectiveTest
class AvoidHardcodedRoutePathsInUiTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidHardcodedRoutePathsInUi();
    super.setUp();

    newFile('$testPackageLibPath/fake_router.dart', '''
class BuildContext {
  void go(String location) {}
  void push(String location) {}
  void replace(String location) {}
}

class GoRouter {
  static GoRouter of(BuildContext context) => GoRouter();
  void go(String location) {}
}

abstract final class AppRoutes {
  static const String home = '/home';
  static String productDetails(String id) => '/products/\$id';
}
''');
  }

  Future<void> test_appRoutesConstantsAndBuilders_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/home/home_page.dart',
      '''
import 'package:test/fake_router.dart';

void navigate(BuildContext context, String id) {
  context.go(AppRoutes.home);
  context.push(AppRoutes.productDetails(id));
  GoRouter.of(context).go(AppRoutes.home);
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_hardcodedLiteralsAndInterpolations_reportLint() async {
    final content = '''
import 'package:test/fake_router.dart';

void navigate(BuildContext context, String id) {
  context.go('/home');
  context.push('/products/\$id');
  GoRouter.of(context).go('/checkout');
}
''';
    final file = newFile(
      '$testPackageLibPath/widgets/nav_bar.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf("'/home'"), "'/home'".length),
      lint(content.indexOf(r"'/products/$id'"), r"'/products/$id'".length),
      lint(content.indexOf("'/checkout'"), "'/checkout'".length),
    ]);
  }
}
