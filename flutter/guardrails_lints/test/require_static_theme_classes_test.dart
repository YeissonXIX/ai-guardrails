// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_static_theme_classes.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireStaticThemeClassesTest);
}

@reflectiveTest
class RequireStaticThemeClassesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireStaticThemeClasses();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
abstract class ThemeExtension<T extends ThemeExtension<T>> {
  const ThemeExtension();
}
''');
  }

  Future<void> test_abstractFinalAndThemeExtension_areValid() async {
    final file = newFile(
      '$testPackageLibPath/theme/app_tokens.dart',
      '''
import 'package:test/fake_flutter.dart';

abstract final class AppSpacing {
  static const double md = 16;
}

class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final int value;
  const AppSemanticColors(this.value);
}

class _PrivateHelper {
  final int x = 1;
}

Object keep() => _PrivateHelper();
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_nonAbstractFinalOrInstanceMembers_reportLint() async {
    final content = '''
class AppSpacing {
  final double md = 16;

  AppSpacing();

  double doubled() => md * 2;
}
''';
    final file = newFile(
      '$testPackageLibPath/theme/app_spacing.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('AppSpacing {'), 'AppSpacing'.length),
      lint(content.indexOf('md = 16'), 'md'.length),
      lint(content.indexOf('AppSpacing();'), 'AppSpacing();'.length),
      lint(content.indexOf('doubled'), 'doubled'.length),
    ]);
  }
}
