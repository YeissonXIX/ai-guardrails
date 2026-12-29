// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_layer_imports_in_theme.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidLayerImportsInThemeTest);
}

@reflectiveTest
class AvoidLayerImportsInThemeTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidLayerImportsInTheme();
    super.setUp();

    newFile('$testPackageLibPath/theme/app_colors.dart', '''
abstract final class AppColors {}
''');

    newFile('$testPackageLibPath/utils/color_utils.dart', '''
abstract final class ColorUtils {}
''');

    newFile('$testPackageLibPath/config/app_environment.dart', '''
class AppEnvironment {}
''');

    newFile('$testPackageLibPath/domain/models/order.dart', '''
class Order {}
''');

    newFile('$testPackageLibPath/pages/home/home_page.dart', '''
class HomePage {}
''');

    newFile('$testPackageLibPath/widgets/app_button.dart', '''
class AppButton {}
''');

    newFile('$testPackageLibPath/ui/helpers/order_display_helper.dart', '''
abstract final class OrderDisplayHelper {}
''');
  }

  Future<void> test_siblingThemeUtilsAndConfigNotDuplicated_areValid() async {
    final file = newFile(
      '$testPackageLibPath/theme/app_theme.dart',
      '''
import 'package:test/theme/app_colors.dart';
import 'package:test/utils/color_utils.dart';
import 'package:test/config/app_environment.dart';

abstract final class AppTheme {
  static Object build() => [AppColors, ColorUtils, AppEnvironment];
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_domainPagesAndWidgetsInTheme_reportLint() async {
    final content = '''
import 'package:test/domain/models/order.dart';
import 'package:test/pages/home/home_page.dart';
import '../widgets/app_button.dart';

abstract final class BadTheme {
  static Object build() => [Order, HomePage, AppButton];
}
''';
    final file = newFile(
      '$testPackageLibPath/theme/bad_theme.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/domain/models/order.dart'"),
        "'package:test/domain/models/order.dart'".length,
      ),
      lint(
        content.indexOf("'package:test/pages/home/home_page.dart'"),
        "'package:test/pages/home/home_page.dart'".length,
      ),
      lint(
        content.indexOf("'../widgets/app_button.dart'"),
        "'../widgets/app_button.dart'".length,
      ),
    ]);
  }

  Future<void> test_uiHelpersInTheme_reportsLint() async {
    final content = '''
import 'package:test/ui/helpers/order_display_helper.dart';

abstract final class BadHelperTheme {
  static Object build() => OrderDisplayHelper;
}
''';
    final file = newFile(
      '$testPackageLibPath/theme/bad_helper_theme.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'package:test/ui/helpers/order_display_helper.dart'"),
        "'package:test/ui/helpers/order_display_helper.dart'".length,
      ),
    ]);
  }

  Future<void> test_themeAndUtilsHelpersInTheme_areValid() async {
    newFile('$testPackageLibPath/theme/helpers/color_lerp.dart', '''
abstract final class ColorLerp {}
''');
    newFile('$testPackageLibPath/utils/helpers/color_math.dart', '''
abstract final class ColorMath {}
''');
    final file = newFile(
      '$testPackageLibPath/theme/good_theme.dart',
      '''
import 'package:test/theme/helpers/color_lerp.dart';
import 'package:test/utils/helpers/color_math.dart';
import 'helpers/color_lerp.dart' as rel;
import '../utils/helpers/color_math.dart' as rel_utils;

abstract final class GoodTheme {
  static Object build() => [
    ColorLerp,
    ColorMath,
    rel.ColorLerp,
    rel_utils.ColorMath,
  ];
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
