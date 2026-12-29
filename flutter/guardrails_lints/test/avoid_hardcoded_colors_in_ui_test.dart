// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_hardcoded_colors_in_ui.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidHardcodedColorsInUiTest);
}

@reflectiveTest
class AvoidHardcodedColorsInUiTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidHardcodedColorsInUi();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class Color {
  const Color(int value);
  const Color.fromARGB(int a, int r, int g, int b);
}

abstract final class Colors {
  static const Color transparent = Color(0x00000000);
  static const Color red = Color(0xFFFF0000);
}

abstract final class CupertinoColors {
  static const Color transparent = Color(0x00000000);
  static const Color activeBlue = Color(0xFF007AFF);
}
''');
  }

  Future<void> test_transparentAndThemeFileColors_areValid() async {
    final uiFile = newFile(
      '$testPackageLibPath/widgets/divider_tile.dart',
      '''
import 'package:test/fake_flutter.dart';

class DividerTile {
  final Color bg = Colors.transparent;
  final Color iosBg = CupertinoColors.transparent;
}
''',
    );
    await assertNoDiagnosticsInFile(uiFile.path);

    final themeFile = newFile(
      '$testPackageLibPath/theme/app_colors.dart',
      '''
import 'package:test/fake_flutter.dart';

abstract final class AppColors {
  static const Color _brand = Color(0xFF112233);
  static const Color _err = Colors.red;
  static Object used() => [_brand, _err];
}
''',
    );
    await assertNoDiagnosticsInFile(themeFile.path);
  }

  Future<void> test_hardcodedColorsInUi_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

class BadCard {
  final Color a = const Color(0xFF123456);
  final Color b = const Color.fromARGB(255, 1, 2, 3);
  final Color c = Colors.red;
  final Color d = CupertinoColors.activeBlue;
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/bad_card.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('const Color(0xFF123456)'),
        'const Color(0xFF123456)'.length,
      ),
      lint(
        content.indexOf('const Color.fromARGB(255, 1, 2, 3)'),
        'const Color.fromARGB(255, 1, 2, 3)'.length,
      ),
      lint(content.indexOf('Colors.red'), 'Colors.red'.length),
      lint(
        content.indexOf('CupertinoColors.activeBlue'),
        'CupertinoColors.activeBlue'.length,
      ),
    ]);
  }

  Future<void> test_hardcodedColorsInUiHelpers_reportLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

abstract final class BadgeColorHelper {
  static const Color badge = Color(0xFF123456);
  static const Color error = Colors.red;
}
''';
    final file = newFile(
      '$testPackageLibPath/modules/app/ui/helpers/badge_color_helper.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('Color(0xFF123456)'),
        'Color(0xFF123456)'.length,
      ),
      lint(content.indexOf('Colors.red'), 'Colors.red'.length),
    ]);
  }
}
