// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_public_raw_colors_in_theme.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidPublicRawColorsInThemeTest);
}

@reflectiveTest
class AvoidPublicRawColorsInThemeTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidPublicRawColorsInTheme();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class Color {
  const Color(int value);
}

class ColorScheme {
  const ColorScheme({required this.primary});
  final Color primary;
}

abstract class ThemeExtension<T extends ThemeExtension<T>> {
  const ThemeExtension();
}
''');
  }

  Future<void> test_privatePaletteAndThemeExtension_areValid() async {
    final file = newFile(
      '$testPackageLibPath/theme/app_colors.dart',
      '''
import 'package:test/fake_flutter.dart';

abstract final class AppColors {
  static const Color _brandPrimary = Color(0xFF123456);

  static const ColorScheme lightColorScheme = ColorScheme(
    primary: _brandPrimary,
  );
}

class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color success;

  const AppSemanticColors({required this.success});
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_publicRawColorsInPalette_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

abstract final class AppColors {
  static const Color gray500 = Color(0xFF888888);

  static Color get danger => const Color(0xFFFF0000);
}
''';
    final file = newFile(
      '$testPackageLibPath/theme/app_colors.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('gray500'), 'gray500'.length),
      lint(content.indexOf('danger'), 'danger'.length),
    ]);
  }
}
