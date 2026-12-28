// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/avoid_public_state_class.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(AvoidPublicStateClassTest);
}

@reflectiveTest
class AvoidPublicStateClassTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidPublicStateClass();
    super.setUp();

    newFile('$testPackageLibPath/fake_flutter.dart', '''
abstract class State<T> {}
''');
  }

  Future<void> test_privateStateClass_isValid() async {
    final file = newFile(
      '$testPackageLibPath/widgets/contact_step.dart',
      '''
import 'package:test/fake_flutter.dart';

class _ContactStepState extends State<Object> {}

Object keep() => _ContactStepState();
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_publicStateClass_reportsLint() async {
    final content = '''
import 'package:test/fake_flutter.dart';

class ContactStepState extends State<Object> {}
''';
    final file = newFile(
      '$testPackageLibPath/pages/checkout/contact_step.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(content.indexOf('ContactStepState'), 'ContactStepState'.length),
    ]);
  }
}
