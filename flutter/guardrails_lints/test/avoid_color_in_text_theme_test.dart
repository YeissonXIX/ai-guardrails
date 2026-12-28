// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_color_in_text_theme.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidColorInTextThemeTest);
}

@reflectiveTest
class AvoidColorInTextThemeTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidColorInTextTheme();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class Color {
  const Color(int value);
}

class TextStyle {
  final double? fontSize;
  final Color? color;
  final Color? backgroundColor;

  const TextStyle({this.fontSize, this.color, this.backgroundColor});
}

class TextTheme {
  final TextStyle? bodyMedium;
  final TextStyle? titleLarge;

  const TextTheme({this.bodyMedium, this.titleLarge});
}

class InputDecorationTheme {
  final TextStyle? hintStyle;

  const InputDecorationTheme({this.hintStyle});
}
''');
  }

  Future<void> test_colorlessTypographyAndComponentThemeColor_areValid() async {
    final typoFile = newFile(
      '$testPackageLibPath/theme/app_typography.dart',
      '''
import 'package:test/fake_flutter.dart';

abstract final class AppTypography {
  static const TextTheme textTheme = TextTheme(
    bodyMedium: TextStyle(fontSize: 14),
    titleLarge: TextStyle(fontSize: 22, color: null),
  );
}
''',
    );
    await assertNoDiagnosticsInFile(typoFile.path);

    final themeFile = newFile(
      '$testPackageLibPath/theme/app_theme.dart',
      '''
import 'package:test/fake_flutter.dart';

abstract final class AppTheme {
  static InputDecorationTheme buildInputTheme(Color muted) {
    return InputDecorationTheme(
      hintStyle: TextStyle(color: muted),
    );
  }
}
''',
    );
    await assertNoDiagnosticsInFile(themeFile.path);
  }

  Future<void> test_hardcodedColorInTextTheme_reportsLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

abstract final class AppTypography {
  static const TextTheme textTheme = TextTheme(
    bodyMedium: TextStyle(fontSize: 14, color: Color(0xFF000000)),
    titleLarge: TextStyle(fontSize: 22, backgroundColor: Color(0xFFFFFFFF)),
  );
}
''';
    final file = newFile(
      '$testPackageLibPath/theme/app_typography.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('color: Color(0xFF000000)'),
        'color: Color(0xFF000000)'.length,
      ),
      lint(
        content.indexOf('backgroundColor: Color(0xFFFFFFFF)'),
        'backgroundColor: Color(0xFFFFFFFF)'.length,
      ),
    ]);
  }
}
