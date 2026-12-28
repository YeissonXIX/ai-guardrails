// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:flutter_guardrails_lints/src/rules/require_class_member_order.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveTests(RequireClassMemberOrderTest);
}

@reflectiveTest
class RequireClassMemberOrderTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RequireClassMemberOrder();
    super.setUp();
  }

  Future<void> test_fieldsConstructorsMethodsOrder_isValid() async {
    final file = newFile(
      '$testPackageLibPath/domain/models/person.dart',
      '''
class Person {
  final String name;
  final int age;

  const Person({required this.name, required this.age});

  bool get isAdult => age >= 18;
  String greet() => 'Hi \$name';
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }

  Future<void> test_fieldsAfterConstructorAndConstructorAfterMethod_reportLint() async {
    final content = '''
class Person {
  const Person({required this.name});

  final String name;

  String greet() => name;

  Person.empty() : name = '';
}
''';
    final file = newFile(
      '$testPackageLibPath/domain/models/person.dart',
      content,
    );

    await assertDiagnosticsInFile(file.path, [
      lint(
        content.indexOf('final String name'),
        'final String name'.length,
        messageContainsAll: ['Fields must be declared before constructors'],
      ),
      lint(
        content.indexOf('Person.empty'),
        'Person.empty'.length,
        messageContainsAll: ['Constructors must be declared after fields'],
      ),
    ]);
  }

  Future<void> test_generatedFiles_areIgnored() async {
    final file = newFile(
      '$testPackageLibPath/domain/models/person.g.dart',
      '''
class PersonGenerated {
  PersonGenerated(this.name);
  final String name;
}
''',
    );
    await assertNoDiagnosticsInFile(file.path);
  }
}
