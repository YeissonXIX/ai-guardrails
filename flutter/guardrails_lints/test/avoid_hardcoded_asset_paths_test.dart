// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_hardcoded_asset_paths.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidHardcodedAssetPathsTest);
}

@reflectiveTest
class AvoidHardcodedAssetPathsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidHardcodedAssetPaths();
    super.setUp();
  }

  Future<void> test_appAssetsClassAndNormalStrings_areValid() async {
    final file = newFile(
      '$testPackageLibPath/widgets/app_assets.dart',
      '''
abstract final class AppAssets {
  static const String logo = 'assets/images/logo.png';
}

class LogoWidget {
  final String path = AppAssets.logo;
  final String label = 'No assets available';
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_hardcodedAssetLiteralsInUi_reportLint() async {
    final content = '''
class BadImage {
  final String a = 'assets/images/hero.png';
  String icon(String name) => 'assets/icons/\$name.svg';
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/bad_image.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf("'assets/images/hero.png'"),
        "'assets/images/hero.png'".length,
      ),
      lint(
        content.indexOf(r"'assets/icons/$name.svg'"),
        r"'assets/icons/$name.svg'".length,
      ),
    ]);
  }
}
