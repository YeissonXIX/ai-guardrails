// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_custom_global_key.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidCustomGlobalKeyTest);
}

@reflectiveTest
class AvoidCustomGlobalKeyTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidCustomGlobalKey();
    super.setUp();

    newPackage('flutter').addFile('lib/widgets.dart', '''
abstract class State<T> {}
class FormState extends State<Object> {}
class GlobalKey<T extends State<Object>> {
  const GlobalKey();
}
''');
    writeTestPackageConfig2();
  }

  Future<void> test_frameworkGlobalKeyAndUntypedGlobalKey_areValid() async {
    final file = newFile(
      '$testPackageLibPath/pages/checkout/checkout_page.dart',
      '''
import 'package:flutter/widgets.dart';

class CheckoutPage {
  final formKey = GlobalKey<FormState>();
  final anyKey = GlobalKey();
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_customStateGlobalKey_reportsLint() async {
    final content = '''
import 'package:flutter/widgets.dart';

class _StepState extends State<Object> {}

class CheckoutPage {
  final stepKey = GlobalKey<_StepState>();
}
''';
    final file = newFile(
      '$testPackageLibPath/pages/checkout/bad_checkout_page.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('GlobalKey<_StepState>'),
        'GlobalKey<_StepState>'.length,
      ),
    ]);
  }
}
