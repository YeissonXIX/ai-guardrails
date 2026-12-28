// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_icon_button_tooltip.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireIconButtonTooltipTest);
}

@reflectiveTest
class RequireIconButtonTooltipTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireIconButtonTooltip();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
class IconButton {
  const IconButton({required Object icon, required void Function() onPressed, String? tooltip});
  const IconButton.filled({required Object icon, required void Function() onPressed, String? tooltip});
  const IconButton.outlined({required Object icon, required void Function() onPressed, String? tooltip});
}

class Tooltip {
  const Tooltip({required String message, required Object child});
}
''');
  }

  Future<void> test_tooltipProvidedOrWrappedInTooltip_isValid() async {
    final file = newFile(
      '$testPackageLibPath/widgets/toolbar.dart',
      '''
import 'package:test/fake_flutter.dart';

Object buildToolbar() {
  return [
    IconButton(icon: Object(), onPressed: () {}, tooltip: 'Close'),
    IconButton.filled(icon: Object(), onPressed: () {}, tooltip: 'Add'),
    Tooltip(
      message: 'Edit',
      child: IconButton(icon: Object(), onPressed: () {}),
    ),
  ];
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_missingOrNullTooltip_reportsLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

Object buildBadToolbar() {
  return [
    IconButton(icon: Object(), onPressed: () {}),
    IconButton.outlined(icon: Object(), onPressed: () {}, tooltip: null),
  ];
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/bad_toolbar.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('IconButton('), 'IconButton'.length),
      lint(
        content.indexOf('IconButton.outlined'),
        'IconButton.outlined'.length,
      ),
    ]);
  }
}
