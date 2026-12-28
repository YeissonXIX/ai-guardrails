// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_nested_conditional_expressions.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidNestedConditionalExpressionsTest);
}

@reflectiveTest
class AvoidNestedConditionalExpressionsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidNestedConditionalExpressions();
    super.setUp();
  }

  Future<void> test_singleLevelTernary_isValid() async {
    final file = newFile(
      '$testPackageLibPath/widgets/status_badge.dart',
      '''
String badgeLabel(bool isActive) => isActive ? 'Active' : 'Inactive';
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_nestedTernaryAndInterpolationTernary_reportLint() async {
    final content = '''
String badStatus(bool a, bool b) {
  final x = a ? 'A' : (b ? 'B' : 'C');
  final y = 'Status: \${a ? 'On' : 'Off'}';
  return '\$x \$y';
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/home/bad_status.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf("b ? 'B' : 'C'"), "b ? 'B' : 'C'".length),
      lint(content.indexOf("a ? 'On' : 'Off'"), "a ? 'On' : 'Off'".length),
    ]);
  }
}
